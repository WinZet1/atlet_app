"""Build the on-device SigLIP 2 vision encoder. Run on Linux or macOS with Python 3.11.

    python -m pip install torch==2.6.0 --index-url https://download.pytorch.org/whl/cpu
    python -m pip install coremltools==8.3.0 transformers==4.51.3 numpy==1.26.4
    python Scripts/export_food_model.py

Only the vision tower is exported. Text and all network dependencies stay off the phone.
"""
import hashlib
import subprocess
from pathlib import Path

import coremltools as ct
import coremltools.optimize.coreml as optimize
import numpy as np
import torch
from transformers import SiglipVisionConfig, SiglipVisionModel

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "build" / "FoodEncoder.mlpackage"
MODEL = "google/siglip2-base-patch16-384"
REVISION = "f775b65a79762255128c981547af89addcfe0f88"
SHA256 = "ed72c0ace85020ae610fc817c2538b9cae5a477b012a50859c60af5b3ad30857"


class VisionTower(torch.nn.Module):
    def __init__(self, encoder):
        super().__init__()
        self.encoder = encoder

    def forward(self, pixels):
        return self.encoder(pixel_values=pixels, return_dict=False)[1]


def download_weights():
    weights = ROOT / "build" / "siglip2" / "model.safetensors"
    weights.parent.mkdir(parents=True, exist_ok=True)
    if not weights.exists():
        part = weights.with_suffix(".part")
        subprocess.run(["curl", "-fLsS", "--retry", "3", "--max-time", "600",
                        f"https://huggingface.co/{MODEL}/resolve/{REVISION}/model.safetensors",
                        "-o", str(part)], check=True)
        part.replace(weights)
    with weights.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != SHA256:
            raise ValueError("Unexpected SigLIP 2 checkpoint digest")
    return weights.parent


def main():
    torch.set_num_threads(2)
    config = SiglipVisionConfig(image_size=384)
    encoder, info = SiglipVisionModel.from_pretrained(
        download_weights(), config=config, local_files_only=True, use_safetensors=True,
        attn_implementation="eager", output_loading_info=True,
    )
    if info["missing_keys"] or info["mismatched_keys"]:
        raise ValueError("Incomplete vision tower")
    tower = VisionTower(encoder).eval()
    with torch.no_grad():
        example = torch.linspace(-1.0, 1.0, 3 * 384 * 384).reshape(1, 3, 384, 384)
        traced = torch.jit.trace(tower, example)
        assert traced(example).shape == (1, 768)
        torch.testing.assert_close(tower(-example), traced(-example))

    model = ct.convert(
        traced, convert_to="mlprogram", minimum_deployment_target=ct.target.iOS17,
        inputs=[ct.ImageType(name="photo", shape=example.shape, scale=1 / 127.5,
                             bias=[-1.0] * 3, color_layout=ct.colorlayout.RGB)],
        outputs=[ct.TensorType(name="features", dtype=np.float32)],
        compute_precision=ct.precision.FLOAT16, skip_model_load=True,
    )
    quantization = optimize.OptimizationConfig(
        global_config=optimize.OpLinearQuantizerConfig(
            mode="linear_symmetric", dtype="int8", weight_threshold=4096
        )
    )
    compressed = optimize.linear_quantize_weights(model, config=quantization)
    compressed.author = "Google / SigLIP 2"
    compressed.license = "Apache-2.0"
    compressed.short_description = "Atlet • SigLIP 2 B/16 384, vision only, per-channel int8 weights"
    compressed.user_defined_metadata["source"] = f"https://huggingface.co/{MODEL}/tree/{REVISION}"
    compressed.save(str(OUTPUT))
    size = sum(p.stat().st_size for p in OUTPUT.rglob("*") if p.is_file())
    print(f"Exported {OUTPUT.name} ({size:,} bytes)")
    if not 80_000_000 < size < 104_000_000:
        raise ValueError("Unexpected output size. Verify quantization.")


if __name__ == "__main__":
    main()
