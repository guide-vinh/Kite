import Darwin

/// This process's memory split by region kind (brief KE-E item 1), read in-process: every VM region of the task
/// (`mach_vm_region_recurse`, submaps entered), its dirty and swapped (compressed) pages summed by the region's
/// `user_tag` into a few groups, plus the task's graphics ledger (`TASK_VM_INFO`
/// `ledger_tag_graphics_footprint`, where IOSurface and other graphics memory the task owns is charged whether or not
/// it is mapped). `phys_footprint` is read in the same call, so a caller can report the part no group explains.
/// Dirty pages of a shared object mapped twice count twice; regions with no tag count as `untagged`.
struct TermPerfRegions {
    enum Group: String, CaseIterable {
        case ioSurface = "iosurface"
        case ioAccelerator = "ioaccelerator"
        case mallocTiny = "malloc-tiny"
        case mallocSmall = "malloc-small"
        case mallocMedium = "malloc-medium"
        case mallocLarge = "malloc-large"
        case mallocOther = "malloc-other"
        case coreAnimation = "coreanimation"
        case coreGraphics = "cg-image-raster"
        case untagged
        case otherTagged = "other-tagged"
    }

    /// Bytes per group.
    var bytes: [Group: UInt64]
    /// `ledger_tag_graphics_footprint` + its compressed part, bytes.
    var graphicsLedger: Int64
    /// Memory outside `phys_footprint`, for the fairness check: graphics charged as no-footprint, and purgeable
    /// volatile memory (`ledger_purgeable_volatile` + compressed), bytes.
    var graphicsNoFootprint: Int64
    var purgeableVolatile: Int64
    var physFootprint: UInt64

    /// `user_tag` values from `mach/vm_statistics.h`.
    private static let groupByTag: [UInt32: Group] = [
        88: .ioSurface, // VM_MEMORY_IOSURFACE
        100: .ioAccelerator, // VM_MEMORY_IOACCELERATOR
        7: .mallocTiny, 11: .mallocTiny, // MALLOC_TINY, MALLOC_NANO
        2: .mallocSmall, // MALLOC_SMALL
        12: .mallocMedium, // MALLOC_MEDIUM
        3: .mallocLarge, 4: .mallocLarge, 8: .mallocLarge, 9: .mallocLarge, // LARGE, HUGE, LARGE_REUSABLE, _REUSED
        1: .mallocOther, 13: .mallocOther, // MALLOC (metadata), MALLOC_PROB_GUARD
        51: .coreAnimation, // VM_MEMORY_LAYERKIT
        42: .coreGraphics, 52: .coreGraphics, 54: .coreGraphics, 55: .coreGraphics, 56: .coreGraphics,
        57: .coreGraphics, 58: .coreGraphics, // COREGRAPHICS, CGIMAGE, _DATA, _SHARED, _FRAMEBUFFERS,
        // _BACKINGSTORES, _XALLOC
        0: .untagged,
    ]

    /// The current split, or nil when `task_info` fails.
    static func read() -> TermPerfRegions? {
        guard let info = taskVMInfo() else {
            return nil
        }
        return TermPerfRegions(
            bytes: regionBytes(),
            graphicsLedger: info.ledger_tag_graphics_footprint + info.ledger_tag_graphics_footprint_compressed,
            graphicsNoFootprint: info.ledger_tag_graphics_nofootprint + info.ledger_tag_graphics_nofootprint_compressed,
            purgeableVolatile: info.ledger_purgeable_volatile + info.ledger_purgeable_volatile_compressed,
            physFootprint: info.phys_footprint
        )
    }

    /// `self − earlier` per group, MiB, plus the graphics ledger and the footprint part no region group explains.
    func mebibytes(since earlier: TermPerfRegions, prefix: String) -> [(String, Double)] {
        let mib = TermPerfReport.bytesPerMebibyte
        var rows: [(String, Double)] = Group.allCases.map { group in
            let delta = Double(bytes[group] ?? 0) - Double(earlier.bytes[group] ?? 0)
            return ("\(prefix)\(group.rawValue)-mib", delta / mib)
        }
        let regions = rows.reduce(0) { $0 + $1.1 }
        let footprint = (Double(physFootprint) - Double(earlier.physFootprint)) / mib
        let ledger = Double(graphicsLedger - earlier.graphicsLedger) / mib
        rows.append(("\(prefix)graphics-ledger-mib", ledger))
        rows.append(("\(prefix)footprint-mib", footprint))
        rows.append((
            "\(prefix)graphics-nofootprint-mib",
            Double(graphicsNoFootprint - earlier.graphicsNoFootprint) / mib
        ))
        rows.append(("\(prefix)purgeable-volatile-mib", Double(purgeableVolatile - earlier.purgeableVolatile) / mib))
        rows.append(("\(prefix)unexplained-mib", footprint - regions - ledger))
        return rows
    }

    private static func taskVMInfo() -> task_vm_info_data_t? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(task_self_trap(), task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? info : nil
    }

    /// Dirty + swapped bytes of every region, by group.
    private static func regionBytes() -> [Group: UInt64] {
        let pageSize = UInt64(getpagesize())
        var totals: [Group: UInt64] = [:]
        var address: mach_vm_address_t = 0
        var depth: natural_t = 0
        while true {
            var size: mach_vm_size_t = 0
            var info = vm_region_submap_info_64()
            var count = mach_msg_type_number_t(
                MemoryLayout<vm_region_submap_info_64>.size / MemoryLayout<natural_t>.size
            )
            let status = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    mach_vm_region_recurse(task_self_trap(), &address, &size, &depth, $0, &count)
                }
            }
            guard status == KERN_SUCCESS else {
                return totals
            }
            if info.is_submap != 0 {
                depth += 1
                continue
            }
            let group = groupByTag[info.user_tag] ?? .otherTagged
            totals[group, default: 0] += UInt64(info.pages_dirtied + info.pages_swapped_out) * pageSize
            address += size
        }
    }
}
