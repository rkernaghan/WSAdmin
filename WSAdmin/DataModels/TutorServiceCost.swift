//
//  TutorServiceCost.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-10-07.
//
import Foundation

// This object contains the data and functions for an individual Tutor's rates for a specific Service
//
class TutorServiceCost: Identifiable {
    
    var tutorKey: String			// Unique key for the Tutor
    var tutorName: String			// Tutor name assigned this Service
    var cost1: Double				// Cost1 value for this Service for this Tutor
    var cost2: Double				// Cost2 value for this Service for this Tutor
    var cost3: Double				// Cost3 value for this Service for this Tutor
    var totalCost: Double			// Total Cost value for this Service for this Tutor
    var price1: Double				// Price1 value for this Service for this Tutor
    var price2: Double				// Price2 value for this Service for this Tutor
    var price3: Double				// Price3 value for this Service for this Tutor
    var totalPrice: Double			// Total Price value for this Service for this Tutor
    let id = UUID()
    
    init(tutorKey: String, tutorName: String, cost1: Double, cost2: Double, cost3: Double, price1: Double, price2: Double, price3: Double) {
        self.tutorKey = tutorKey
        self.tutorName = tutorName
        self.cost1 = cost1
        self.cost2 = cost2
        self.cost3 = cost3
        self.totalCost = cost1 + cost2 + cost3
        self.price1 = price1
        self.price2 = price2
        self.price3 = price3
        self.totalPrice = price1 + price2 + price3
    }
 
}
