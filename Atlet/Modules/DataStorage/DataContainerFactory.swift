import Foundation
import SwiftData

enum DataContainerFactory {
    static func makeContainer(inMemory: Bool = false, enableCloudKit: Bool = false) throws -> ModelContainer {
        let schema = Schema(AtletSchemaV1.models)

        #if FULL_CAPABILITIES
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: (!inMemory && enableCloudKit) ? .automatic : .none
        )
        #else
        let _ = enableCloudKit
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        #endif

        return try ModelContainer(
            for: schema,
            migrationPlan: AtletMigrationPlan.self,
            configurations: [configuration]
        )
    }
}
