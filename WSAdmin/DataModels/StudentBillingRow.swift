//
//  StudentBillingRow.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-10-18.
//

// StudentBillingRow holds an instance of one student's billing data attributes for one month.  Data is generated when a CSV file is generated and stored in the StudentBilling spreadsheet.
//
class StudentBillingRow {
	var studentName: String
	var monthBilledSessions: Int
	var monthBilledCost: Double
	var monthBilledRevenue: Double
	var monthBilledProfit: Double
	var totalBilledSessions: Int
	var totalBilledCost: Double
	var totalBilledRevenue: Double
	var totalBilledProfit: Double
	var tutorName: String
	var studentBillingStatus: StudentBillingStatusOption
	var monthValidatedSessions: Int
	var monthValidatedCost: Double
	var monthValidatedRevenue: Double
	var monthValidatedProfit: Double
	var totalValidatedSessions: Int
	var totalValidatedCost: Double
	var totalValidatedRevenue: Double
	var totalValidatedProfit: Double
	
	init(studentName: String, monthBillingSessions: Int, monthBillingCost: Double, monthBillingRevenue: Double, monthBillingProfit: Double, totalBillingSessions: Int, totalBillingCost: Double, totalBillingRevenue: Double, totalBillingProfit: Double, tutorName: String, studentBillingStatus: StudentBillingStatusOption, monthValidatedSessions: Int, monthValidatedCost: Double, monthValidatedRevenue: Double, monthValidatedProfit: Double, totalValidatedSessions: Int, totalValidatedCost: Double, totalValidatedRevenue: Double, totalValidatedProfit: Double) {
		self.studentName = studentName					// Name of Student
		self.monthBilledSessions = monthBillingSessions			// Number of tutoring sessions for the Student for this month
		self.monthBilledCost = monthBillingCost				// Total cost of the tutoring sessions for the Student for this month
		self.monthBilledRevenue = monthBillingRevenue			// Total revenue of the totoring sessions for the Student this month
		self.monthBilledProfit = monthBillingProfit			// Total profit of the tutoring sessions for the Student this month
		self.totalBilledSessions = totalBillingSessions			// Total (from system start) billing sessions for the Student including this month
		self.totalBilledCost = totalBillingCost				// Total (from system start) cost for the Student including this month
		self.totalBilledRevenue = totalBillingRevenue			// Total (from system start) revenue for the Student including this month
		self.totalBilledProfit = totalBillingProfit			// Total (from system start) profit for the Student including this month
		self.tutorName = tutorName					// Tutor name doing the billing
		self.studentBillingStatus = studentBillingStatus		// Student status (Active, Suspended, Deleted)
		self.monthValidatedSessions = monthValidatedSessions		// no longer used (was used for a special function to validate the data)
		self.monthValidatedCost = monthValidatedCost			// no longer used
		self.monthValidatedRevenue = monthValidatedRevenue		// no longer used
		self.monthValidatedProfit = monthValidatedProfit		// no longer used
		self.totalValidatedSessions = totalValidatedSessions		// no longer used
		self.totalValidatedCost = totalValidatedCost			// no longer used
		self.totalValidatedRevenue = totalValidatedRevenue 		// no longer used
		self.totalValidatedProfit = totalValidatedProfit		// no longer used (was used for a special function to validate the data)
		
	}
	
	// Resets a Student's Billed Tutor session, cost, revenue and profit numbers for a month when a Student is billed again after being previously billed that month
	func resetBilledStudentMonth(sessions: Int, cost: Double, revenue: Double, profit: Double) {
		
		self.totalBilledSessions -= sessions
		self.totalBilledCost -= cost
		self.totalBilledRevenue -= revenue
		self.totalBilledProfit -= profit
		
		self.monthBilledSessions = 0
		self.monthBilledCost = 0.0
		self.monthBilledRevenue = 0.0
		self.monthBilledProfit = 0.0
	}
}

