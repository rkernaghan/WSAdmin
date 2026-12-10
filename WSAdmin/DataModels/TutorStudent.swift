//
//  TutorStudent.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-06.
//

import Foundation

// This object contains the the data and initialization function for Tutor Student (a Student assigned to a specific Tutor).  This data is stored in the
// Tutor Details sheet for the Tutor.
class TutorStudent: Identifiable {
    
	var studentKey: String
	var studentName: String
	var clientName: String
	var clientEmail: String
	var clientPhone: String
	var assignedDate: String
	var lastBilledDate: String
	let id = UUID()
    
	init(studentKey: String, studentName: String, clientName: String, clientEmail: String, clientPhone: String, assignedDate: String) {
		self.studentKey = studentKey				// The key of the Student
		self.studentName = studentName				// The name of the Student
		self.clientName = clientName				// The client name of the Student
		self.clientEmail = clientEmail				// The client email of the Student
		self.clientPhone = clientPhone				// The phone number of the client
		self.assignedDate = assignedDate			// The date the Student was assigned to a Tutor
		self.lastBilledDate = "N/A"

    }
    
    
}
