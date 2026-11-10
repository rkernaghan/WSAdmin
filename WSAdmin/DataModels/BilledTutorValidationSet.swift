//
//  BilledTutorValidationSet.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2026-11-08.
//

import Foundation

// TutorBillingMonth manages the Tutor billing stat data stored in the Tutor Billing Summary <year> spreadsheet.
//
class TutorBillingValidationSet {
	
	var  tutorBillingValidationTutors = [TutorBillingValidationTutors]()
	
	
	func findBilledTutorByName(billedTutorName: String) -> (Bool, Int) {
		
		if let index = tutorBillingValidationTutors.firstIndex(
			where: { $0.tutorName == billedTutorName }
		) {
			return (true, index)
		}
		return (false, 0)
	}
		
	func addNewBilledTutor(tutorName: String, totalCost: Double, totalRevenue: Double, totalProfit: Double, totalSessions: Int, totalHours: Double) {
		let newTutor = TutorBillingValidationTutors(tutorName: tutorName, totalCost: totalCost, totalRevenue: totalRevenue, totalProfit: totalProfit, totalSessions: totalSessions, totalHours: totalHours)
		self.tutorBillingValidationTutors.append(newTutor)
	}
	
}

class TutorBillingValidationTutors {
	var billingTutorYears = [TutorBillingValidationYears]()
	var tutorName: String
	var totalTutorCost: Double
	var totalTutorRevenue: Double
	var totalTutorProfit: Double
	var totalTutorSessions: Int
	var totalTutorHours: Double
	
	init(tutorName: String, totalCost: Double, totalRevenue: Double, totalProfit: Double, totalSessions: Int, totalHours: Double) {
		self.tutorName = tutorName
		self.totalTutorCost = totalCost
		self.totalTutorRevenue = totalRevenue
		self.totalTutorProfit = totalProfit
		self.totalTutorSessions = totalSessions
		self.totalTutorHours = totalHours
	}
	
	func findBilledTutorYear(billedTutorYear: Int) -> (Bool, Int) {
		
		if let index = billingTutorYears.firstIndex(
			where: { $0.billingYear == billedTutorYear }
		) {
			return (true, index)
		}
		return (false, 0)
	}
	
	func addNewBilledTutorYear(tutorYear: Int) {
		let newYear = TutorBillingValidationYears(billingYear: tutorYear)
		self.billingTutorYears.append(newYear)
	}
	
}

class TutorBillingValidationYears {
	var billingYear: Int
	
	var q1TutorRevenue: Double = 0.0
	var q1TutorCost: Double = 0.0
	var q1TutorProfit: Double = 0.0
	var q1TutorHours: Double = 0.0
	var q1TutorSessions: Int = 0
	
	var q2TutorRevenue: Double  = 0.0
	var q2TutorCost: Double = 0.0
	var q2TutorProfit: Double = 0.0
	var q2TutorHours: Double = 0.0
	var q2TutorSessions: Int = 0

	var q3TutorRevenue: Double = 0.0
	var q3TutorCost: Double = 0.0
	var q3TutorProfit: Double = 0.0
	var q3TutorHours: Double = 0.0
	var q3TutorSessions: Int = 0

	var q4TutorRevenue: Double = 0.0
	var q4TutorCost: Double = 0.0
	var q4TutorProfit: Double = 0.0
	var q4TutorHours: Double = 0.0
	var q4TutorSessions: Int = 0
	
	init(billingYear: Int) {
		self.billingYear = billingYear
	}
}

