//
//  TutorService.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-06.
//

import Foundation

// This object contains the the data and functions for Tutor Service (a Service assigned to a specific Tutor).  This data is stored in the
// Tutor Details sheet for the Tutor.
@Observable class TutorService: Identifiable {
	
	var serviceKey: String				// Key of the Service
	var timesheetServiceName: String		// Name of the Service to display in the Timesheet
	var invoiceServiceName: String			// Name of the Service to display in the Invoice to clients
	var billingType: BillingTypeOption		// Service Billing type (Fixed, Variable)
	var cost1: Double				// Service cost value 1
	var cost2: Double
	var cost3: Double
	var totalCost: Double				// Total cost
	var price1: Double				// Service price value 1
	var price2: Double
	var price3: Double
	var totalPrice: Double				// Total price
	let id = UUID()
	
	init(serviceKey: String, timesheetName: String, invoiceName: String,  billingType: BillingTypeOption, cost1: Double, cost2: Double, cost3: Double, price1: Double, price2: Double, price3: Double) {
		self.serviceKey = serviceKey
		self.timesheetServiceName = timesheetName
		self.invoiceServiceName = invoiceName
		self.billingType = billingType
		self.cost1 = cost1
		self.cost2 = cost2
		self.cost3 = cost3
		self.totalCost = cost1 + cost2 + cost3
		self.price1 = price1
		self.price2 = price2
		self.price3 = price3
		self.totalPrice = price1 + price2 + price3
	}
	
	// computeSessionCostPrice takes a duration for a tutoring session and computes the quantity, rate, cost and price used in an invoice based on Billing Type
	// This is the basic billing formula for a tutoring session
	func computeSessionCostPrice(duration: Int) -> (Double, Double, Double, Double) {
		
		var cost: Double = 0.0
		var price: Double = 0.0
		var quantity: Double = 0.0
		var rate: Double = 0.0
		
		rate = price1 + price2 + price3
		if billingType == .Fixed {
			quantity = 1.0
			cost = cost1 + cost2 + cost3
			price = rate
		} else {
			quantity = Double(duration) / 60.0
			cost = quantity * cost1 + cost2 + cost3
			price = quantity * price1 + price2 + price3
		}
		
		return(quantity, rate, cost, price)
	}
	
}
