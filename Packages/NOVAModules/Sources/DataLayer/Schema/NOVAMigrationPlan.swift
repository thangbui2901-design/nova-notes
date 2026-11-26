import Foundation
import SwiftData

/// Schema migration plan for NOVA Notes.
/// Future schema changes (V2, V3...) append to `schemas` and define lightweight/custom `stages`.
public enum NOVAMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [NOVASchemaV1.self]
    }

    public static var stages: [MigrationStage] {
        []
    }

    public static var currentSchema: Schema {
        Schema(versionedSchema: NOVASchemaV1.self)
    }
}
