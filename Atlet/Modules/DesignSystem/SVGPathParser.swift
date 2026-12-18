import CoreGraphics
import Foundation

enum SVGPathParser {
    static func parseViewBox(_ raw: String) -> CGRect {
        let nums = raw
            .split { $0 == " " || $0 == "," || $0 == "\n" || $0 == "\t" }
            .compactMap { Double($0) }
        guard nums.count >= 4 else { return CGRect(x: 0, y: 0, width: 700, height: 1300) }
        return CGRect(x: nums[0], y: nums[1], width: nums[2], height: nums[3])
    }

    static func parseClipPolygon(_ pointsString: String) -> CGPath? {
        let nums = extractNumbers(from: pointsString)
        guard nums.count >= 6 else { return nil }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: nums[0], y: nums[1]))
        var idx = 2
        while idx + 1 < nums.count {
            path.addLine(to: CGPoint(x: nums[idx], y: nums[idx + 1]))
            idx += 2
        }
        path.closeSubpath()
        return path
    }

    static func parse(_ d: String) -> CGPath {
        let path = CGMutablePath()
        let chars = Array(d.unicodeScalars)
        let count = chars.count
        var index = 0

        var currentPoint = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var currentCommand: Character = "M"

        func skipSeparators() {
            while index < count {
                let v = chars[index].value
                if v == 0x20 || v == 0x09 || v == 0x0A || v == 0x0D || v == 0x2C {
                    index += 1
                } else {
                    break
                }
            }
        }

        func isCommand(_ sc: UnicodeScalar) -> Bool {
            let v = sc.value
            return (v >= 65 && v <= 90) || (v >= 97 && v <= 122)
        }

        func readNumber() -> Double? {
            skipSeparators()
            guard index < count else { return nil }
            if isCommand(chars[index]) { return nil }

            let start = index
            if chars[index] == "-" || chars[index] == "+" {
                index += 1
            }
            var seenDigit = false
            while index < count, chars[index].value >= 48, chars[index].value <= 57 {
                seenDigit = true
                index += 1
            }
            if index < count, chars[index] == "." {
                index += 1
                while index < count, chars[index].value >= 48, chars[index].value <= 57 {
                    seenDigit = true
                    index += 1
                }
            }
            if seenDigit, index < count, (chars[index] == "e" || chars[index] == "E") {
                let expPos = index
                index += 1
                if index < count, (chars[index] == "+" || chars[index] == "-") {
                    index += 1
                }
                var expDigits = false
                while index < count, chars[index].value >= 48, chars[index].value <= 57 {
                    expDigits = true
                    index += 1
                }
                if !expDigits {
                    index = expPos
                }
            }
            guard seenDigit else {
                index = start
                return nil
            }
            let token = String(chars[start..<index].map { Character($0) })
            return Double(token)
        }

        func readFlag() -> Bool? {
            skipSeparators()
            guard index < count else { return nil }
            let c = chars[index]
            if c == "0" {
                index += 1
                return false
            }
            if c == "1" {
                index += 1
                return true
            }
            return nil
        }

        while index < count {
            skipSeparators()
            guard index < count else { break }

            if isCommand(chars[index]) {
                currentCommand = Character(chars[index])
                index += 1
                if currentCommand == "Z" || currentCommand == "z" {
                    path.closeSubpath()
                    currentPoint = subpathStart
                    lastCubicControl = nil
                    lastQuadControl = nil
                    continue
                }
            }

            switch currentCommand {
            case "M", "m":
                guard let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let target = currentCommand == "m"
                    ? CGPoint(x: currentPoint.x + x, y: currentPoint.y + y)
                    : CGPoint(x: x, y: y)
                path.move(to: target)
                currentPoint = target
                subpathStart = target
                lastCubicControl = nil
                lastQuadControl = nil
                // Subsequent coordinate pairs after M/m are treated as implicit L/l
                currentCommand = (currentCommand == "m") ? "l" : "L"

            case "L", "l":
                guard let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let target = currentCommand == "l"
                    ? CGPoint(x: currentPoint.x + x, y: currentPoint.y + y)
                    : CGPoint(x: x, y: y)
                path.addLine(to: target)
                currentPoint = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "H", "h":
                guard let x = readNumber() else { index += 1; continue }
                let targetX = currentCommand == "h" ? currentPoint.x + x : x
                let target = CGPoint(x: targetX, y: currentPoint.y)
                path.addLine(to: target)
                currentPoint = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "V", "v":
                guard let y = readNumber() else { index += 1; continue }
                let targetY = currentCommand == "v" ? currentPoint.y + y : y
                let target = CGPoint(x: currentPoint.x, y: targetY)
                path.addLine(to: target)
                currentPoint = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "C", "c":
                guard let x1 = readNumber(), let y1 = readNumber(),
                      let x2 = readNumber(), let y2 = readNumber(),
                      let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let rel = currentCommand == "c"
                let cp1 = CGPoint(x: rel ? currentPoint.x + x1 : x1, y: rel ? currentPoint.y + y1 : y1)
                let cp2 = CGPoint(x: rel ? currentPoint.x + x2 : x2, y: rel ? currentPoint.y + y2 : y2)
                let end = CGPoint(x: rel ? currentPoint.x + x : x, y: rel ? currentPoint.y + y : y)
                path.addCurve(to: end, control1: cp1, control2: cp2)
                lastCubicControl = cp2
                lastQuadControl = nil
                currentPoint = end

            case "S", "s":
                guard let x2 = readNumber(), let y2 = readNumber(),
                      let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let rel = currentCommand == "s"
                let cp1: CGPoint
                if let prev = lastCubicControl {
                    cp1 = CGPoint(x: 2 * currentPoint.x - prev.x, y: 2 * currentPoint.y - prev.y)
                } else {
                    cp1 = currentPoint
                }
                let cp2 = CGPoint(x: rel ? currentPoint.x + x2 : x2, y: rel ? currentPoint.y + y2 : y2)
                let end = CGPoint(x: rel ? currentPoint.x + x : x, y: rel ? currentPoint.y + y : y)
                path.addCurve(to: end, control1: cp1, control2: cp2)
                lastCubicControl = cp2
                lastQuadControl = nil
                currentPoint = end

            case "Q", "q":
                guard let x1 = readNumber(), let y1 = readNumber(),
                      let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let rel = currentCommand == "q"
                let cp = CGPoint(x: rel ? currentPoint.x + x1 : x1, y: rel ? currentPoint.y + y1 : y1)
                let end = CGPoint(x: rel ? currentPoint.x + x : x, y: rel ? currentPoint.y + y : y)
                path.addQuadCurve(to: end, control: cp)
                lastQuadControl = cp
                lastCubicControl = nil
                currentPoint = end

            case "T", "t":
                guard let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let rel = currentCommand == "t"
                let cp: CGPoint
                if let prev = lastQuadControl {
                    cp = CGPoint(x: 2 * currentPoint.x - prev.x, y: 2 * currentPoint.y - prev.y)
                } else {
                    cp = currentPoint
                }
                let end = CGPoint(x: rel ? currentPoint.x + x : x, y: rel ? currentPoint.y + y : y)
                path.addQuadCurve(to: end, control: cp)
                lastQuadControl = cp
                lastCubicControl = nil
                currentPoint = end

            case "A", "a":
                guard let rx = readNumber(), let ry = readNumber(),
                      let angle = readNumber(),
                      let largeArc = readFlag(),
                      let sweep = readFlag(),
                      let x = readNumber(), let y = readNumber() else { index += 1; continue }
                let rel = currentCommand == "a"
                let end = CGPoint(x: rel ? currentPoint.x + x : x, y: rel ? currentPoint.y + y : y)
                appendEllipticalArc(
                    to: path,
                    from: currentPoint,
                    to: end,
                    rx: abs(rx),
                    ry: abs(ry),
                    xAxisRotationDegrees: angle,
                    largeArc: largeArc,
                    sweep: sweep
                )
                currentPoint = end
                lastCubicControl = nil
                lastQuadControl = nil

            default:
                index += 1
            }
        }

        return path
    }

    private static func extractNumbers(from text: String) -> [Double] {
        var result: [Double] = []
        let scalars = Array(text.unicodeScalars)
        var i = 0
        while i < scalars.count {
            let v = scalars[i].value
            if (v >= 48 && v <= 57) || v == 45 || v == 43 || v == 46 {
                let start = i
                if v == 45 || v == 43 { i += 1 }
                while i < scalars.count && ((scalars[i].value >= 48 && scalars[i].value <= 57) || scalars[i].value == 46) {
                    i += 1
                }
                if let val = Double(String(scalars[start..<i].map { Character($0) })) {
                    result.append(val)
                }
            } else {
                i += 1
            }
        }
        return result
    }

    /// Standard SVG W3C F.6.5 / F.6.6 elliptical arc parameterization into cubic Bezier segments.
    private static func appendEllipticalArc(
        to path: CGMutablePath,
        from p0: CGPoint,
        to p1: CGPoint,
        rx initialRx: Double,
        ry initialRy: Double,
        xAxisRotationDegrees: Double,
        largeArc: Bool,
        sweep: Bool
    ) {
        if p0 == p1 { return }
        if initialRx < 1e-6 || initialRy < 1e-6 {
            path.addLine(to: p1)
            return
        }

        var rx = initialRx
        var ry = initialRy
        let phi = xAxisRotationDegrees * .pi / 180.0
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)

        let dx2 = (p0.x - p1.x) / 2.0
        let dy2 = (p0.y - p1.y) / 2.0
        let x1p = cosPhi * dx2 + sinPhi * dy2
        let y1p = -sinPhi * dx2 + cosPhi * dy2

        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1.0 {
            let root = sqrt(lambda)
            rx *= root
            ry *= root
        }

        let rxSq = rx * rx
        let rySq = ry * ry
        let x1pSq = x1p * x1p
        let y1pSq = y1p * y1p

        let num = max(0.0, rxSq * rySq - rxSq * y1pSq - rySq * x1pSq)
        let den = max(1e-12, rxSq * y1pSq + rySq * x1pSq)
        var coef = sqrt(num / den)
        if largeArc == sweep { coef = -coef }

        let cxp = coef * ((rx * y1p) / ry)
        let cyp = coef * (-(ry * x1p) / rx)

        let cx = cosPhi * cxp - sinPhi * cyp + (p0.x + p1.x) / 2.0
        let cy = sinPhi * cxp + cosPhi * cyp + (p0.y + p1.y) / 2.0

        func vecAngle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy
            let len = max(1e-12, sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy)))
            let clamped = max(-1.0, min(1.0, dot / len))
            let ang = acos(clamped)
            return (ux * vy - uy * vx < 0) ? -ang : ang
        }

        let ux = (x1p - cxp) / rx
        let uy = (y1p - cyp) / ry
        let vx = (-x1p - cxp) / rx
        let vy = (-y1p - cyp) / ry

        let theta1 = vecAngle(1, 0, ux, uy)
        var dTheta = vecAngle(ux, uy, vx, vy)
        if !sweep && dTheta > 0 { dTheta -= 2.0 * .pi }
        if sweep && dTheta < 0 { dTheta += 2.0 * .pi }

        let segments = max(1, Int(ceil(abs(dTheta) / (.pi / 2.0))))
        let delta = dTheta / Double(segments)

        for seg in 0..<segments {
            let t1 = theta1 + Double(seg) * delta
            let t2 = t1 + delta
            let alpha = (4.0 / 3.0) * tan((t2 - t1) / 4.0)

            let cosT1 = cos(t1), sinT1 = sin(t1)
            let cosT2 = cos(t2), sinT2 = sin(t2)

            let ep1x = cosT1 - alpha * sinT1
            let ep1y = sinT1 + alpha * cosT1
            let ep2x = cosT2 + alpha * sinT2
            let ep2y = sinT2 - alpha * cosT2

            func mapPoint(_ ex: Double, _ ey: Double) -> CGPoint {
                let x = cosPhi * (rx * ex) - sinPhi * (ry * ey) + cx
                let y = sinPhi * (rx * ex) + cosPhi * (ry * ey) + cy
                return CGPoint(x: x, y: y)
            }

            let cp1 = mapPoint(ep1x, ep1y)
            let cp2 = mapPoint(ep2x, ep2y)
            let endPt = (seg == segments - 1) ? p1 : mapPoint(cosT2, sinT2)
            path.addCurve(to: endPt, control1: cp1, control2: cp2)
        }
    }
}
