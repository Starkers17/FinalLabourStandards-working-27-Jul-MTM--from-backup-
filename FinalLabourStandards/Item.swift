//
//  Item.swift
//  FinalLabourStandards
//
//  Created by Sean Stark on 27/7/2025.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
