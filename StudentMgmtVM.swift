//
//  StudentMgmtVM.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-04.
//

import Foundation

@MainActor
@Observable class StudentMgmtVM  {
    
	func addNewStudent(referenceData: ReferenceData, studentName: String, contactFirstName: String, contactLastName: String, contactEmail: String, contactPhone: String, contactAddress1: String, contactAddress2: String, contactCity: String, contactState: String, contactZipCode: String, location: String) async -> (Bool, String) {
		
		// Pre-flight optimistic lock check before anything is changed or saved
		if let conflictMessage = await referenceData.preflightReferenceDataLockCheck() {
			await AppLogger.shared.log(conflictMessage, level: .error)
			return (false, conflictMessage)
		}

		var completionFlag: Bool = true
		var logMessage: String = ""
		
		logMessage = "INFO: Adding Student: \(studentName), ContactFirstName: \(contactFirstName), ContactLastName: \(contactLastName), ContactEmail: \(contactEmail), ContactPhone: \(contactPhone), ContactAddress1: \(contactAddress1), ContactAddress2: \(contactAddress2), ContactCity: \(contactCity), ContactState: \(contactState), contactZipCode: \(contactZipCode), Location: \(location)"
		await AppLogger.shared.log(logMessage, newLine: true)
		
		var result: Bool = true
		var studentBillingFileID: String = ""
		
		referenceData.students.addNewStudent(studentName: studentName, contactFirstName: contactFirstName, contactLastName: contactLastName, contactEmail: contactEmail, contactPhone: contactPhone, contactAddress1: contactAddress1, contactAddress2: contactAddress2, contactCity: contactCity, contactState: contactState, contactZipCode: contactZipCode, location: location, referenceData: referenceData)
		
		let saveStudentsResult = await referenceData.students.saveStudentData()
		if !saveStudentsResult {
			completionFlag = false
			logMessage = "ERROR: could not save Student Data to ReferenceData spreadsheet when adding new Student: \(studentName)"
			await AppLogger.shared.log(logMessage)
		} else {
			logMessage = "INFO: Student: \(studentName) added to Reference Data"
			await AppLogger.shared.log(logMessage, level: .info)
			
			referenceData.dataCounts.increaseTotalStudentCount()
			let saveCountsFlag = await referenceData.dataCounts.saveDataCounts()
			if !saveCountsFlag {
				completionFlag = false
				logMessage = "ERROR: could not save Student Count Data Counts to ReferenceData spreadsheet when adding new Student: \(studentName)"
				await AppLogger.shared.log(logMessage)
			} else {
				let(studentFound, studentNum) = referenceData.students.findStudentByName(studentName: studentName)
				if studentFound, let studentNum {
					logMessage = "INFO: Student: \(studentName) added to Reference Data with key: \(referenceData.students.studentsList[studentNum].studentKey)"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .info)
				} else {
					logMessage = "ERROR: Student: \(studentName) not added to Reference Data"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				}

				let (locationFound, locationNum) = referenceData.locations.findLocationByName(locationName: location)
				if locationFound, let locationNum {
					referenceData.locations.locationsList[locationNum].increaseStudentCount()
				} else {
					logMessage = "ERROR: Could not find Location: \(location) to increase Location Count when adding new Student: \(studentName)"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				}
				let saveLocationsResult = await referenceData.locations.saveLocationData()
				if !saveLocationsResult {
					completionFlag = false
					logMessage = "ERROR: could not save Location Count Data Counts to ReferenceData spreadsheet when adding new Student: \(studentName)"
					await AppLogger.shared.log(logMessage)
				} else {
					
					let (prevMonthName, billingYear) = getPrevMonthYear()
					let studentBillingFileName = studentBillingFileNamePrefix + billingYear
					
					let studentBillingMonth = StudentBillingMonth(monthName: prevMonthName)
					
					// Get the File ID of the Billed Student spreadsheet for the year
					do {
						(result, studentBillingFileID) = try await getFileID(fileName: studentBillingFileName)
						if !result {
							completionFlag = false
							logMessage = "ERROR: Could not get fileID for file: \(studentBillingFileName) when adding new Student\(studentName)"
							await AppLogger.shared.log(logMessage)
						} else {
							// Read in the Billed Students for the previous month
							let getStudentBillingFlag = await studentBillingMonth.getStudentBillingMonth(monthName: prevMonthName, studentBillingFileID: studentBillingFileID, loadValidatedData: false)
							if !getStudentBillingFlag {
								completionFlag = false
								logMessage = "ERROR: Could not load Student Billing Month: \(studentBillingFileName) \(prevMonthName) when adding new Student: \(studentName)"
								await AppLogger.shared.log(logMessage)
							} else {
								// Add the new Student to Billed Student list for the month
								let (billedStudentFound, billedStudentNum) = studentBillingMonth.findBilledStudentByStudentName(billedStudentName: studentName)
								if billedStudentFound == false {
									studentBillingMonth.addNewBilledStudent(studentName: studentName)
								} else {
									logMessage = "ERROR: Student: \(studentName) already in Billed Student Month for \(studentBillingFileName) \(prevMonthName)"
									await AppLogger.shared.log(logMessage, level: .error)
								}
								// Save the updated Billed Student list for the month
								let saveStudentBillingFlag = await studentBillingMonth.saveStudentBillingMonth(studentBillingFileID: studentBillingFileID, billingMonth: prevMonthName, saveValidatedStudentData: false)
								if !saveStudentBillingFlag {
									completionFlag = false
									logMessage = "ERROR: Could not save Student Billing Month: \(studentBillingFileName) \(prevMonthName) when adding new Student: \(studentName)"
									await AppLogger.shared.log(logMessage)
								} else {
									logMessage = "INFO: Student: \(studentName) added to Billed Student Month for \(studentBillingFileName) \(prevMonthName)"
									await AppLogger.shared.log(logMessage)
								}
							}
						}
					} catch {
						completionFlag = false
						logMessage = "ERROR: Could not get fileID for file: \(studentBillingFileName) when adding new Student: \(studentName)"
						print(logMessage)
						await AppLogger.shared.log(logMessage)
					}
					
				}
			}
		}
		return(completionFlag, logMessage)
	}
    
	func updateStudent(referenceData: ReferenceData, studentKey: String, studentName: String, originalStudentName: String, contactFirstName: String, contactLastName: String, contactEmail: String, contactPhone: String, contactAddress1: String, contactAddress2: String, contactCity: String, contactState: String, contactZipCode: String, location: String) async -> (Bool, String) {
		
		// Pre-flight optimistic lock check before anything is changed or saved
		if let conflictMessage = await referenceData.preflightReferenceDataLockCheck() {
			await AppLogger.shared.log(conflictMessage, level: .error)
			return (false, conflictMessage)
		}


		var completionFlag: Bool = true
		var logMessage: String = ""
		
		logMessage = "INFO: Updating Student: \(originalStudentName), New Name: \(studentName), ContactFirstName: \(contactFirstName), ContactLastName: \(contactLastName), ContactEmail: \(contactEmail), ContactPhone: \(contactPhone), ContactAddress1: \(contactAddress1), ContactAddress2: \(contactAddress2), ContactCity: \(contactCity), ContactState: \(contactState), contactZipCode: \(contactZipCode), Location: \(location)"
		await AppLogger.shared.log(logMessage, newLine: true)
		
		let (foundFlag, studentNum) = referenceData.students.findStudentByKey(studentKey: studentKey)
		guard foundFlag, let studentNum else {
			logMessage = "ERROR: Could not find Student: \(originalStudentName) with key \(studentKey) in Reference Data when updating Student"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			return(false, logMessage)
		}
		let originalLocation = referenceData.students.studentsList[studentNum].studentLocation
		let originalEmail = referenceData.students.studentsList[studentNum].studentContactEmail
		let originalPhone = referenceData.students.studentsList[studentNum].studentContactPhone
		let originalClientLastName = referenceData.students.studentsList[studentNum].studentContactLastName
		let originalClientFirstName = referenceData.students.studentsList[studentNum].studentContactFirstName
		
		referenceData.students.studentsList[studentNum].studentName = studentName
		referenceData.students.studentsList[studentNum].studentContactFirstName = contactFirstName
		referenceData.students.studentsList[studentNum].studentContactLastName = contactLastName
		referenceData.students.studentsList[studentNum].studentContactEmail = contactEmail
		referenceData.students.studentsList[studentNum].studentContactPhone = contactPhone
		referenceData.students.studentsList[studentNum].studentContactAddress1 = contactAddress1
		referenceData.students.studentsList[studentNum].studentContactAddress2 = contactAddress2
		referenceData.students.studentsList[studentNum].studentContactCity = contactCity
		referenceData.students.studentsList[studentNum].studentContactState = contactState
		referenceData.students.studentsList[studentNum].studentContactZipCode = contactZipCode
		referenceData.students.studentsList[studentNum].studentLocation = location
		
		completionFlag = await referenceData.students.saveStudentData()
		if completionFlag {
			logMessage = "INFO: Student: \(studentName) updated in Reference Data"
			await AppLogger.shared.log(logMessage)
			
			// Update the Locations count of Students at each Location if the Student's Location was changed in the update
			if location != originalLocation {
				let (originalLocationFound, originalLocationNum) = referenceData.locations.findLocationByName(locationName: originalLocation)
				if originalLocationFound, let originalLocationNum {
					referenceData.locations.locationsList[originalLocationNum].decreaseStudentCount()
				} else {
					logMessage = "ERROR: Could not find Location: \(originalLocation) to decrease Location Count for Student: \(studentName)"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				}
				let (locationFound, locationNum) = referenceData.locations.findLocationByName(locationName: location)
				if locationFound, let locationNum {
					referenceData.locations.locationsList[locationNum].increaseStudentCount()
				} else {
					logMessage = "ERROR: Could not find Location: \(location) to increase Location Count for Student: \(studentName)"
					print(logMessage)
					await AppLogger.shared.log(logMessage)
				}
				completionFlag = await referenceData.locations.saveLocationData()
			}
			
			if completionFlag {
				if studentName != originalStudentName || originalEmail != contactEmail || originalPhone != contactPhone || originalClientFirstName != contactFirstName || originalClientLastName != contactLastName {
					// Change the Student data in any Tutors that Students is assigned to (check all assigned Tutors in case Student assigned to more than one in a month)
					for tutor in referenceData.tutors.tutorsList {
						if tutor.tutorStatus == .TutorAssigned {
							guard completionFlag else { break }
							guard await referenceData.ensureTutorDetailsLoaded(tutorID: tutor.id) else {
								logMessage = "ERROR: could not load Tutor Details for Tutor: \(tutor.tutorName) when updating Student: \(studentName)"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
								continue
							}
							
							let (tutorStudentFound, tutorStudentNum) = tutor.findTutorStudentByKey(studentKey: studentKey)
							if tutorStudentFound, let tutorStudentNum {
								tutor.tutorStudents[tutorStudentNum].studentName = studentName
								tutor.tutorStudents[tutorStudentNum].clientName = contactFirstName + " " + contactLastName
								tutor.tutorStudents[tutorStudentNum].clientEmail = contactEmail
								tutor.tutorStudents[tutorStudentNum].clientPhone = contactPhone
								completionFlag = await tutor.saveTutorStudentData(tutorName: tutor.tutorName)
								if !completionFlag {
									logMessage = "ERROR: Could not save Student: \(studentName) in Tutor Student List for Tutor: \(tutor.tutorName)"
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .info)
								} else {
									logMessage = "INFO: Updating Student: \(studentName) in Tutor Student List for Tutor: \(tutor.tutorName)"
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .info)
								}
							}
						}
					}
					
					// Change the name in the Student Billing spreadsheet for the previous month and current month (in case this month already billed and Student in this month's Student Tutor sheet)
					let (prevMonthName, prevMonthYear) = getPrevMonthYear()
					let renamePrevResult = await self.renameStudentInBilledStudentMonth(originalStudentName: originalStudentName, newStudentName: studentName, monthName: prevMonthName, yearName: prevMonthYear)
					if !renamePrevResult {
						completionFlag = false
						logMessage = "ERROR: Error renaming Student: \(studentName) in Billed Student Month \(prevMonthName)"
						await AppLogger.shared.log(logMessage, level: .error)
					} else {
						logMessage = "INFO: Student: \(studentName) renamed in Billed Student Month \(prevMonthName)"
						await AppLogger.shared.log(logMessage)
					}
					
					let (currentMonthName, currentMonthYear) = getCurrentMonthYear()
					let renameCurrentResult = await self.renameStudentInBilledStudentMonth(originalStudentName: originalStudentName, newStudentName: studentName, monthName: currentMonthName, yearName: currentMonthYear)
					// If Student not found in current Billed Student month, it may not be an error as the Student may not have been billed yet
				}
			} else {
				logMessage = "ERROR: Could not update Location count data when updating Student: \(studentName)"
				await AppLogger.shared.log(logMessage, level: .error)
			}
		} else {
			logMessage = "ERROR: Could not save Student data for Student: \(studentName)"
			await AppLogger.shared.log(logMessage, level: .error)
		}
		return(completionFlag, logMessage)
	}
    
	// This function renames a Student in a Billed Student Month sheet
	func renameStudentInBilledStudentMonth(originalStudentName: String, newStudentName: String, monthName: String, yearName: String) async -> Bool {
		var completionResult: Bool = true
		var logMessage: String
		
		var result: Bool = false
		var studentBillingFileID: String = ""
		
		let studentBillingFileName = studentBillingFileNamePrefix + yearName
		
		let studentBillingMonth = StudentBillingMonth(monthName: monthName)
		
		// Get the fileID of the Billed Student spreadsheet for the year
		do {
			(result, studentBillingFileID) = try await getFileID(fileName: studentBillingFileName)
			if !result {
				completionResult = false
			} else {
				// Read the data from the Billed Student spreadsheet for the previous month
				completionResult = await studentBillingMonth.getStudentBillingMonth(monthName: monthName, studentBillingFileID: studentBillingFileID, loadValidatedData: false)
				if completionResult {
					// Add new the Student to Billed Student list for the month
					let (billedStudentFound, billedStudentNum) = studentBillingMonth.findBilledStudentByStudentName(billedStudentName: originalStudentName)
					if billedStudentFound {
						studentBillingMonth.studentBillingRows[billedStudentNum].studentName = newStudentName
						// Save the updated Billed Student list for the month
						completionResult = await studentBillingMonth.saveStudentBillingMonth(studentBillingFileID: studentBillingFileID, billingMonth: monthName, saveValidatedStudentData: false)
						if completionResult {
							logMessage = "INFO: Student: \(originalStudentName) renamed to \(newStudentName) in Billed Student Month \(studentBillingFileName) \(monthName)"
							await AppLogger.shared.log(logMessage)
						} else {
							logMessage = "ERROR: Student: \(originalStudentName) could not be renamed in Billed Student Month \(studentBillingFileName) \(monthName)"
							await AppLogger.shared.log(logMessage, level: .error)
						}
					} else {
						logMessage = "WARNING: Billed Student: \(originalStudentName) not found in Billed Student sheet for \(monthName) \(yearName)"
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .warning)
						completionResult = false
					}
				}
			}
		} catch {
			logMessage = "ERROR: Could not get FileID for file: \(studentBillingFileName)"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			completionResult = false
		}
		return(completionResult)
	}
	
	
	func validateNewStudent(referenceData: ReferenceData, studentName: String, contactFirstName: String, contactLastName: String, contactEmail: String, contactPhone: String, contactAddress1: String, contactAddress2: String, contactCity: String, contactState: String, contactZipCode: String, locationName: String) -> (Bool, String) {
		var validationResult: Bool = true
		var validationMessage: String = " "
		
		if studentName == "" || studentName == " " {
			validationResult = false
			validationMessage = "Student Name cannot be blank\n"
		} else {
			
			if contactFirstName == "" || contactFirstName == " " {
				validationResult = false
				validationMessage = "Contact First Name cannot be blank\n"
			}
			
			if contactLastName == "" || contactLastName == " " {
				validationResult = false
				validationMessage = "Contact Last Name cannot be blank\n"
			}
			
			let (studentFoundFlag, studentNum) = referenceData.students.findStudentByName(studentName: studentName)
			if studentFoundFlag {
				validationResult = false
				validationMessage = "Student Name \(studentName) Already Exists\n"
			}
			
			var commaFlag = studentName.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Student Name: \(studentName) Contains a Comma\n"
			}
			
			commaFlag = contactFirstName.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact Fist Name: \(contactFirstName) Contains a Comma\n"
			}
			
			commaFlag = contactLastName.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact Fist Name: \(contactLastName) Contains a Comma\n"
			}
			
			commaFlag = contactAddress1.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact Address1: \(contactAddress1) Contains a Comma\n"
			}
			
			commaFlag = contactAddress2.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact Address2: \(contactAddress2) Contains a Comma\n"
			}
			
			commaFlag = contactCity.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact City: \(contactCity) Contains a Comma\n"
			}
			
			commaFlag = contactState.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact State: \(contactState) Contains a Comma\n"
			}
			
//			let (locationFoundFlag, locationNum) = referenceData.locations.findLocationByName(locationName: contactCity)
//			if !locationFoundFlag {
//				validationResult = false
//				validationMessage = "Error: Contact City: \(contactCity) Not in Locations List\n"
//			}
			
			let validEmailFlag = isValidEmail(contactEmail)
			if !validEmailFlag {
				validationResult = false
				validationMessage += " Error: Email \(contactEmail) is Not Valid\n"
			}
			
			let validPhoneFlag = isValidPhone(contactPhone)
			if !validPhoneFlag {
				validationResult = false
				validationMessage += "Error: Phone Number \(contactPhone) Is Not Valid\n"
			}
			
			if locationName == " " || locationName == "" {
				validationResult = false
				validationMessage += "Error: No Location selected\n"
			}
		}
		
		return(validationResult, validationMessage)
	}
	
	func validateUpdatedStudent(referenceData: ReferenceData, studentName: String, originalStudentName: String, contactFirstName: String, contactLastName: String, contactEmail: String, contactPhone: String, contactAddress1: String, contactAddress2: String, contactCity: String, contactState: String, contactZipCode: String, locationName: String) -> (Bool, String) {
		var validationResult: Bool = true
		var validationMessage: String = " "
		
		if studentName == "" || studentName == " " {
			validationResult = false
			validationMessage = "Student Name cannot be blank\n"
		} else {
			
			if contactFirstName == "" || contactFirstName == " " {
				validationResult = false
				validationMessage = "Contact First Name cannot be blank\n"
			}
			
			if contactLastName == "" || contactLastName == " " {
				validationResult = false
				validationMessage = "Contact Lastt Name cannot be blank\n"
			}
			
			let (studentFoundFlag, studentNum) = referenceData.students.findStudentByName(studentName: studentName)
			if studentFoundFlag && originalStudentName != studentName {
				validationResult = false
				validationMessage = "Error: New Student name \(studentName) already exists\n"
			}
			
			var commaFlag = studentName.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Student Name: \(studentName) Contains a Comma\n"
			}
			
			commaFlag = contactFirstName.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Guadian First Name: \(contactFirstName) Contains a Comma\n"
			}
			
			commaFlag = contactLastName.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Guadian Last Name: \(contactLastName) Contains a Comma\n"
			}
			
			commaFlag = contactAddress1.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact Address1: \(contactAddress1) Contains a Comma\n"
			}
			
			commaFlag = contactAddress2.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact Address2: \(contactAddress2) Contains a Comma\n"
			}
			
			commaFlag = contactCity.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact City: \(contactCity) Contains a Comma\n"
			}
			
			commaFlag = contactState.contains(",")
			if commaFlag {
				validationResult = false
				validationMessage = "Error: Contact State: \(contactState) Contains a Comma\n"
			}
			
//			let (locationFoundFlag, locationNum) = referenceData.locations.findLocationByName(locationName: contactCity)
//			if !locationFoundFlag {
//				validationResult = false
//				validationMessage = "Error: Contact City: \(contactCity) Not in Locations List\n"
//			}
			
			let validEmailFlag = isValidEmail(contactEmail)
			if !validEmailFlag {
				validationResult = false
				validationMessage += " Error: Email \(contactEmail) is Not Valid\n"
			}
			
			let validPhoneFlag = isValidPhone(contactPhone)
			if !validPhoneFlag {
				validationResult = false
				validationMessage += "Error: Phone Number \(contactPhone) Is Not Valid\n"
			}
		}
		
		return(validationResult, validationMessage)
	}
    
	// This function checks if the  email address associated with a Student is valid
	func isValidEmail(_ email: String) -> Bool {
		let emailRegex = "^[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,64}$"
		let emailPredicate = NSPredicate(format: "SELF MATCHES[c] %@", emailRegex)
		return emailPredicate.evaluate(with: email)
	}
	
	// This funciton checks if the phone number associated with a Student is valid
	func isValidPhone(_ phone: String)-> Bool {
		let phoneRegex = "(\\([0-9]{3}\\) |[0-9]{3}-)[0-9]{3}-[0-9]{4}"
		let phonePredicate = NSPredicate(format: "SELF MATCHES[c] %@", phoneRegex)
		return phonePredicate.evaluate(with: phone)
	}
    
	// This function changes a Student's Status to "Deleted"
	func deleteStudentSet(studentIndex: Set<Student.ID>, referenceData: ReferenceData) async -> (Bool, String) {
		
		var deleteResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		var result: Bool = true
		var studentBillingFileID: String = ""
		
		for objectID in studentIndex {
			if let index = referenceData.students.studentsList.firstIndex(where: {$0.id == objectID} ) {
				logMessage = "INFO: Deleting Student: \(referenceData.students.studentsList[index].studentName)"
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				if let conflictMessage = await referenceData.preflightReferenceDataLockCheck() {
					deleteResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					continue
				}
				print(logMessage)
				// Check that the Student is not assigned to a Tutor and is not already deleted
				if referenceData.students.studentsList[index].studentStatus != .StudentAssigned && referenceData.students.studentsList[index].studentStatus != .StudentDeleted && referenceData.students.studentsList[index].studentStatus != .StudentReassigned {
					// Change the Student's Status to Deleted and save the updated Student List data
					let studentNum = index
					referenceData.students.studentsList[studentNum].markDeleted()
					let saveStudentResult = await referenceData.students.saveStudentData()
					if !saveStudentResult {
						logMessage = "ERROR: Could not save Student Data when deleting Student: \(referenceData.students.studentsList[studentNum].studentName)"
						errorMessage += logMessage + "\n"
						deleteResult = false
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					} else {
						logMessage = "INFO: Student: \(referenceData.students.studentsList[studentNum].studentName) marked Deleted in Reference Data"
						await AppLogger.shared.log(logMessage, level: .info)
						
						// Decrease the system count of Active Students
						referenceData.dataCounts.decreaseActiveStudentCount()
						let saveDataResult = await referenceData.dataCounts.saveDataCounts()
						if !saveDataResult {
							logMessage = "ERROR: could not save Data Counts when deleting Student"
							errorMessage += logMessage
							deleteResult = false
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						}
						
						// Decrease the counts of Students at the Location
						let (locationFound, locationNum) = referenceData.locations.findLocationByName(locationName: referenceData.students.studentsList[studentNum].studentLocation)
						if !locationFound {
							deleteResult = false
							logMessage = "Error: Could not find Location: \(referenceData.students.studentsList[studentNum].studentLocation) when deleting Student: \(referenceData.students.studentsList[studentNum].studentName)"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						} else if let locationNum {
							referenceData.locations.locationsList[locationNum].decreaseStudentCount()
							// Save the updated Location List data
							let saveLocationResult = await referenceData.locations.saveLocationData()
							if !saveLocationResult {
								deleteResult = false
								logMessage = "ERROR: Could not save Locations Data when deleting Student: \(referenceData.students.studentsList[studentNum].studentName)"
								errorMessage += logMessage + "\n"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
							} else {
								// Mark Student deleted in the Billed Student list for previous month
								let (prevMonthName, billingYear) = getPrevMonthYear()
								let studentBillingFileName = studentBillingFileNamePrefix + billingYear
								
								let studentBillingMonth = StudentBillingMonth(monthName: prevMonthName)
								
								// Get the File ID of the Billed Student spreadsheet for the year
								do {
									let (getFileIDResult, studentBillingFileID) = try await getFileID(fileName: studentBillingFileName)
									if !getFileIDResult {
										deleteResult = false
										logMessage = "ERROR: Could not get File ID for Student Billing FileName: \(studentBillingFileName)"
										errorMessage += logMessage + "\n"
										print(logMessage)
										await AppLogger.shared.log(logMessage, level: .error)
									} else {
										// Read in the Billed Students for the previous month
										let getBillingMonthResult = await studentBillingMonth.getStudentBillingMonth(monthName: prevMonthName, studentBillingFileID: studentBillingFileID, loadValidatedData: false)
										if !getBillingMonthResult {
											logMessage = "Error: could not load Student Billing Month for \(prevMonthName) when deleting Student: \(referenceData.students.studentsList[studentNum].studentName)"
											errorMessage += logMessage + "\n"
											deleteResult = false
											print(logMessage)
											await AppLogger.shared.log(logMessage, level: .error)
											
										} else {
											// Remove the Student from the Billed Student list for the month
											let studentName = referenceData.students.studentsList[studentNum].studentName
											let (billedStudentFound, billedStudentNum) = studentBillingMonth.findBilledStudentByStudentName(billedStudentName: studentName)
											if billedStudentFound == false {
												deleteResult = false
												logMessage = "ERROR: Could not find Student: \(studentName) in the Billed Student List for month \(prevMonthName)"
												errorMessage += logMessage + "\n"
												print(logMessage)
												await AppLogger.shared.log(logMessage, level: .error)
											}
											studentBillingMonth.deleteBilledStudent(billedStudentNum: billedStudentNum)
											// Save the updated Billed Student list for the month
											let saveBillingMonthResult = await studentBillingMonth.saveStudentBillingMonth(studentBillingFileID: studentBillingFileID, billingMonth: prevMonthName, saveValidatedStudentData: false)
											if !saveBillingMonthResult {
												logMessage = "ERROR: Could not save Student Billing Data when deleting Student: \(referenceData.students.studentsList[studentNum].studentName) from \(studentBillingFileName) \(prevMonthName)"
												errorMessage += logMessage + "\n"
												deleteResult = false
												print(logMessage)
												await AppLogger.shared.log(logMessage, level: .error)
											} else {
												logMessage = "INFO: Student: \(studentName) deleted from Student Billing Data \(studentBillingFileName) \(prevMonthName)"
												await AppLogger.shared.log(logMessage)
											}
										}
									}
								} catch {
									deleteResult = false
									logMessage = "ERROR: Could not get FileID of \(studentBillingFileName) deleting Student: \(referenceData.students.studentsList[studentNum].studentName)\n"
									errorMessage += logMessage + "\n"
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .error)
								}
							}
						}
					}
					
				} else {
					logMessage = "WARNING: Student: \(referenceData.students.studentsList[index].studentName) cannot be Deleted when status is \(referenceData.students.studentsList[index].studentStatus)\n"
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
					deleteResult = false
				}
			}
		}
	
		
		return(deleteResult, errorMessage)
	}
	
	// This function changes a Student's Status from "Deleted" to "Active"
	func undeleteStudentSet(studentIndex: Set<Student.ID>, referenceData: ReferenceData) async -> (Bool, String) {
		var unDeleteResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		var studentName: String = "unknown "
		
		for objectID in studentIndex {
			if let index = referenceData.students.studentsList.firstIndex(where: {$0.id == objectID} ) {
				studentName = referenceData.students.studentsList[index].studentName
				logMessage = "INFO: Undeleting Student: \(studentName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				if let conflictMessage = await referenceData.preflightReferenceDataLockCheck() {
					unDeleteResult = false
					logMessage = conflictMessage
					errorMessage += logMessage
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					continue
				}
				
				if referenceData.students.studentsList[index].studentStatus == .StudentDeleted {
					let studentNum = index
					// Change the Student's Status to "Active" and save the Student List data
					referenceData.students.studentsList[studentNum].markUndeleted()
					let saveStudentResult = await referenceData.students.saveStudentData()
					if saveStudentResult {
						referenceData.dataCounts.increaseActiveStudentCount()
						let (locationFound, locationNum) = referenceData.locations.findLocationByName(locationName: referenceData.students.studentsList[studentNum].studentLocation)
						if locationFound, let locationNum {
							referenceData.locations.locationsList[locationNum].increaseStudentCount()
						} else {
							logMessage = "ERROR: Could not find Location: \(referenceData.students.studentsList[studentNum].studentLocation) to increase Location Count when Undeleting Student: \(studentName)"
							unDeleteResult = false
							errorMessage += logMessage
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						}
						let saveLocationResult = await referenceData.locations.saveLocationData()
						if !saveLocationResult {
							logMessage = "ERROR: could not save Location data when Undeleting Student"
							unDeleteResult = false
							errorMessage += logMessage
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						}
					} else {
						logMessage = "ERROR: could not save Student data when Undeleting Student: \(referenceData.students.studentsList[index].studentName)"
						unDeleteResult = false
						errorMessage += logMessage
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					}
					
				} else {
					logMessage = "WARNING: Student: \(referenceData.students.studentsList[index].studentName) cannot be Undeleted when Status is \(referenceData.students.studentsList[index].studentStatus)\n"
					print(logMessage)
					unDeleteResult = false
					errorMessage += logMessage
				}
			}
		}
		let saveDataResult = await referenceData.dataCounts.saveDataCounts()
		if !saveDataResult {
			logMessage = "ERROR: Could not save Data Counts when Undeleting Student: \(studentName)"
			unDeleteResult = false
			errorMessage += logMessage
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
		}
		
		return(unDeleteResult, errorMessage)
	}
    
	// This function assigns a Student to a Tutor
	func assignStudentSet(studentNum: Int, tutorIndex: Set<Tutor.ID>, referenceData: ReferenceData) async -> (Bool, String){
		var assignResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		var studentName: String = "unknown"
		let dateFormatter = DateFormatter()
		dateFormatter.locale = Locale(identifier: "en_US_POSIX")
		dateFormatter.dateFormat = "yyyy/MM/dd"
		
		for objectID in tutorIndex {
			if let tutorNum = referenceData.tutors.tutorsList.firstIndex(where: {$0.id == objectID} ) {
				studentName = referenceData.students.studentsList[studentNum].studentName
				logMessage = "INFO: Assigning Student: \(studentName) to Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				if let conflictMessage = await referenceData.preflightLockCheck(tutorID: objectID) {
					assignResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				// Check that the Student Status is "Unassigned"
				} else if referenceData.students.studentsList[studentNum].studentStatus == .StudentUnassigned {
//					let tutorKey = referenceData.students.studentsList[studentNum].studentTutorKey
					
					referenceData.students.studentsList[studentNum].assignTutor(tutorNum: tutorNum, referenceData: referenceData)
					assignResult = await referenceData.students.saveStudentData()
					if !assignResult {
						logMessage = "ERROR: could not save Student Data when assigning Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName) to Student: \(referenceData.students.studentsList[studentNum].studentName)"
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					} else if await !referenceData.ensureTutorDetailsLoaded(tutorID: objectID) {
						// Must have the Tutor's existing Students/Services loaded before
						// appending, otherwise addNewTutorStudent below would save an
						// in-memory tutorStudents array missing everyone loaded from
						// the sheet, wiping out the Tutor's other assigned Students.
						assignResult = false
						logMessage = "ERROR: could not load Tutor Details for Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName) before assigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					} else {
						let assignedDate = dateFormatter.string(from: Date())
						let client = referenceData.students.studentsList[studentNum].studentContactFirstName + " " + referenceData.students.studentsList[studentNum].studentContactLastName
						let newTutorStudent = TutorStudent(studentKey: referenceData.students.studentsList[studentNum].studentKey, studentName: studentName, clientName: client, clientEmail: referenceData.students.studentsList[studentNum].studentContactEmail, clientPhone: referenceData.students.studentsList[studentNum].studentContactPhone, assignedDate: assignedDate)
						assignResult = await referenceData.tutors.tutorsList[tutorNum].addNewTutorStudent(newTutorStudent: newTutorStudent)
						if !assignResult {
							logMessage = "ERROR: could not save Tutor Details data for Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName) when assigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						} else {
							assignResult = await referenceData.tutors.saveTutorData()                    // increased Student count
							if !assignResult {
								logMessage = "ERROR: Could not save Tutor Data when assigning Student: \(referenceData.students.studentsList[studentNum].studentName) to Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
							} else {
								logMessage = "INFO: Tutor data saved when assigning Student: \(referenceData.students.studentsList[studentNum].studentName) to Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .info)
							}
						}
					}
				} else {
					assignResult = false
					logMessage = "WARNING: Student: \(studentName) can not be assigned when status is \(referenceData.students.studentsList[studentNum].studentStatus)\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
				}
			}
		}
	
		return(assignResult, logMessage)
	}
	
	// The Reassign function allows a Student to be assigned to more than one Tutor to allow billing to be completed for the original Tutor.  This function assigns a Student to a Tutor in the
	// Reference data without unassigning the Student from the original Tutor in the original Tutor's Tutor Details sheet.
	func reassignStudentSet(studentNum: Int, tutorIndex: Set<Tutor.ID>, referenceData: ReferenceData) async -> (Bool, String){
		var reassignResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		var studentName: String = "unknown"
		let dateFormatter = DateFormatter()
		dateFormatter.dateFormat = "yyyy/MM/dd"
		
		for objectID in tutorIndex {
			if let newTutorNum = referenceData.tutors.tutorsList.firstIndex(where: {$0.id == objectID} ) {
				studentName = referenceData.students.studentsList[studentNum].studentName
				logMessage = "INFO: Reassigning Student: \(studentName) to Tutor: \(referenceData.tutors.tutorsList[newTutorNum].tutorName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				if let conflictMessage = await referenceData.preflightLockCheck(tutorID: objectID) {
					reassignResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					continue
				}
				
				if referenceData.students.studentsList[studentNum].studentStatus == .StudentAssigned {
					let (originalTutorFound, originalTutorNum) = referenceData.tutors.findTutorByKey(tutorKey: referenceData.students.studentsList[studentNum].studentCurrentTutorKey)
					if newTutorNum != originalTutorNum {
						// Get current Tutor name and key
						let tutorKey = referenceData.students.studentsList[studentNum].studentCurrentTutorKey
						let tutorName = referenceData.students.studentsList[studentNum].studentCurrentTutorName
						// Set the current Tutor as the previous Tutor in the Reference data
						referenceData.students.studentsList[studentNum].setPreviousTutor( tutorKey: tutorKey, tutorName: tutorName)
						// Assign the Student to the new Tutor
						referenceData.students.studentsList[studentNum].assignTutor(tutorNum: newTutorNum, referenceData: referenceData)
						referenceData.students.studentsList[studentNum].studentStatus = .StudentReassigned
						let saveStudentResult = await referenceData.students.saveStudentData()
						if saveStudentResult {
							logMessage = "INFO: Reference data for Student: \(studentName) updated"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .info)
							
							// Ensure Tutor Student data loaded for the Tutor receiving reassigned Student
							guard await referenceData.ensureTutorDetailsLoaded(tutorID: objectID) else {
								logMessage = "ERROR: could not load Tutor Details for Tutor: \(tutorName) when reassigning Student: \(studentName)"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
								continue
							}
							
							let assignedDate = dateFormatter.string(from: Date())
							let newTutorStudent = TutorStudent(studentKey: referenceData.students.studentsList[studentNum].studentKey, studentName: studentName, clientName: referenceData.students.studentsList[studentNum].studentContactFirstName + " " + referenceData.students.studentsList[studentNum].studentContactLastName, clientEmail: referenceData.students.studentsList[studentNum].studentContactEmail, clientPhone: referenceData.students.studentsList[studentNum].studentContactPhone, assignedDate: assignedDate)
							let addTutorResult = await referenceData.tutors.tutorsList[newTutorNum].addNewTutorStudent(newTutorStudent: newTutorStudent)
							if addTutorResult {
								let saveTutorResult = await referenceData.tutors.saveTutorData()                    // increased Student count
								if !saveTutorResult {
									logMessage = "ERROR: could not save Tutor data when reassigning Student: \(referenceData.students.studentsList[studentNum].studentName) from Tutor: \(tutorName)"
									errorMessage += logMessage + "\n"
									reassignResult = false
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .error)
								} else {
									logMessage = "INFO: Student: \(studentName) reassigned to Tutor: \(referenceData.tutors.tutorsList[newTutorNum].tutorName)"
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .info)
								}
							} else {
								reassignResult = false
								logMessage = "ERROR: could not add Student: \(referenceData.students.studentsList[studentNum].studentName) to Tutor Students list for Tutor: \(tutorName)"
								errorMessage += logMessage + "\n"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
							}
						} else {
							logMessage = "ERROR: could not save Student Data when reassigning Student: \(referenceData.students.studentsList[studentNum].studentName) from Tutor: \(tutorName)"
							errorMessage += logMessage + "\n"
							reassignResult = false
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						}
					} else {
						reassignResult = false
						logMessage = "WARNING: Student: \(studentName) can not be reassigned to same Tutor \n"
						errorMessage += logMessage + "\n"
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .warning)
					}
				} else {
					reassignResult = false
					logMessage = "WARNING: Student: \(studentName) can not be reassigned when status is \(referenceData.students.studentsList[studentNum].studentStatus)\n\n"
					errorMessage += logMessage
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
				}
			}
		}
		
		return(reassignResult, errorMessage)
	}
    
	// Unassign a Student by changing Student Status to Unassigned, removing Tutor from Student record, removing Student from Tutor's details sheet and decreasing Tutor's assigned Tutor count in Ref data and Tutor Details.
	// If a Student was Reassigned to a different Tutor, meaning the Student has 2 Tutors assigned during the transition, the Student will be assigned to more than one Tutor and the Tutor to be unassigned from
	// must be selected
	func unassignStudentSet(studentIndex: Set<Student.ID>, referenceData: ReferenceData) async -> (Bool, String){
		var unassignResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		var studentName: String = "unknown"
		
		for objectID in studentIndex {
			if let studentNum = referenceData.students.studentsList.firstIndex(where: {$0.id == objectID} ) {
				studentName = referenceData.students.studentsList[studentNum].studentName
				logMessage = "INFO: Unassigning Student: \(studentName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				var conflictMessage: String? = nil
				if referenceData.students.studentsList[studentNum].studentStatus == .StudentAssigned {
					let (preFound, preTutorNum) = referenceData.tutors.findTutorByKey(tutorKey: referenceData.students.studentsList[studentNum].studentCurrentTutorKey)
					if preFound, let preTutorNum {
						conflictMessage = await referenceData.preflightLockCheck(tutorID: referenceData.tutors.tutorsList[preTutorNum].id)
					}
				}
				
				if let conflictMessage {
					unassignResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				} else if referenceData.students.studentsList[studentNum].studentStatus == .StudentAssigned  {
					let tutorKey = referenceData.students.studentsList[studentNum].studentCurrentTutorKey
					let tutorName = referenceData.students.studentsList[studentNum].studentCurrentTutorName

					referenceData.students.studentsList[studentNum].unAssignTutor()
					let saveStudentResult = await referenceData.students.saveStudentData()
					if saveStudentResult {
						let (foundFlag, tutorNum) = referenceData.tutors.findTutorByKey(tutorKey: tutorKey)
						if foundFlag, let tutorNum {
							// Must load before removeTutorStudent below: an unloaded
							// tutorStudents array would make it a silent no-op (it
							// only removes/saves when the student is found in the
							// array), leaving the Tutor's sheet still showing the
							// Student as assigned even though this reports success.
							if await !referenceData.ensureTutorDetailsLoaded(tutorID: referenceData.tutors.tutorsList[tutorNum].id) {
								unassignResult = false
								logMessage = "ERROR: could not load Tutor Details for Tutor: \(tutorName) when unassigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
								errorMessage += logMessage + "\n"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
							} else {
								let removeTutorResult = await referenceData.tutors.tutorsList[tutorNum].removeTutorStudent(studentKey: referenceData.students.studentsList[studentNum].studentKey)
								if removeTutorResult {
									let saveTutorResult = await referenceData.tutors.saveTutorData()                    // decreased Student count
									if !saveTutorResult {
										logMessage = "Error: could not save Tutor Data when unassigning Student: \(referenceData.students.studentsList[studentNum].studentName) from Tutor: \(tutorName)"
										errorMessage += logMessage + "\n"
										print(logMessage)
										await AppLogger.shared.log(logMessage, level: .error)
										unassignResult = false
									} else {
										logMessage = "INFO: Student: \(studentName) unassigned from Tutor: \(tutorName)"
										print(logMessage)
										await AppLogger.shared.log(logMessage, level: .info)
									}
								} else  {
									logMessage = "ERROR: could not remove Tutor Student when unassigning Student: \(referenceData.students.studentsList[studentNum].studentName) from Tutor: \(tutorName)"
									errorMessage += logMessage + "\n"
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .error)
									unassignResult = false
								}
							}
						} else {
							unassignResult = false
							logMessage = "ERROR: could not find Tutor: \(tutorName) in Tutors list when unassigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
							errorMessage += logMessage + "\n"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						}
					} else {
						unassignResult = false
						logMessage = "ERROR: could not save Student Data when unassigning Student: \(referenceData.students.studentsList[studentNum].studentName) from Tutor: \(tutorName)"
						errorMessage += logMessage + "\n"
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					}
				} else {
					unassignResult = false
					logMessage = "WARNING: Student: \(studentName) can not be Unassigned when status is: \(referenceData.students.studentsList[studentNum].studentStatus)\n"
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
				}
			}
		}
		return(unassignResult, errorMessage)
	}

	// Removes the link of the Student to the original Tutor after a Student has been Reassigned to a new Tutor.
	func unReassignStudentSetFromTutor(studentIndex: Set<Student.ID>, referenceData: ReferenceData) async -> (Bool, String){
		var unreassignResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		
		for objectID in studentIndex {
			if let studentNum = referenceData.students.studentsList.firstIndex(where: {$0.id == objectID} ) {
				let studentName = referenceData.students.studentsList[studentNum].studentName
				logMessage = "INFO: Unreassigning Student: \(studentName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				let (preFound, preTutorNum) = referenceData.tutors.findTutorByKey(tutorKey: referenceData.students.studentsList[studentNum].studentPreviousTutorKey)
				if preFound, let preTutorNum, let conflictMessage = await referenceData.preflightLockCheck(tutorID: referenceData.tutors.tutorsList[preTutorNum].id) {
					unreassignResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					continue
				}
				
				if referenceData.students.studentsList[studentNum].studentStatus == .StudentReassigned  {
					// Get the Tutor key and name of the Tutor originally assigned to Student before the Reassignment
					let tutorKey = referenceData.students.studentsList[studentNum].studentPreviousTutorKey
					let tutorName = referenceData.students.studentsList[studentNum].studentPreviousTutorName
					
					let (foundFlag, tutorNum) = referenceData.tutors.findTutorByKey(tutorKey: tutorKey)
					if foundFlag, let tutorNum {
						// Must load before removeTutorStudent below: an unloaded
						// tutorStudents array would make it a silent no-op (it
						// only removes/saves when the student is found in the
						// array), leaving the Tutor's sheet still showing the
						// Student as assigned even though this reports success.
						if await !referenceData.ensureTutorDetailsLoaded(tutorID: referenceData.tutors.tutorsList[tutorNum].id) {
							unreassignResult = false
							logMessage = "ERROR: could not load Tutor Details for Tutor: \(tutorName) when Unreassigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
							errorMessage += logMessage + "\n"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						} else {
							// Remove the Student from the Tutor Details file of the original Tutor
							let removeTutorResult = await referenceData.tutors.tutorsList[tutorNum].removeTutorStudent(studentKey: referenceData.students.studentsList[studentNum].studentKey)
							if removeTutorResult {
								let saveTutorResult = await referenceData.tutors.saveTutorData()                    // decreased Student count
								if saveTutorResult {
									// Change the Student Status to Assigned from Reassigned and save Student data
									referenceData.students.studentsList[studentNum].studentStatus = .StudentAssigned
									let saveStudentResult = await referenceData.students.saveStudentData()
									if !saveStudentResult {
										logMessage = "ERROR: Could not save Student Reference data unreassigning Student: \(studentName)  from Tutor: \(tutorName)"
										errorMessage += logMessage + "\n"
										unreassignResult = false
										await AppLogger.shared.log(logMessage, level: .error)
									} else {
										logMessage = "INFO: Student: \(studentName) unreassigned from Tutor: \(tutorName)"
										await AppLogger.shared.log(logMessage, level: .info)
									}
								} else {
									unreassignResult = false
									logMessage = "ERROR: could not save Tutor Data for Tutor: \(tutorName) when Unreassigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
									errorMessage += logMessage + "\n"
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .error)
								}
							} else  {
								logMessage = "ERROR: could not remove Tutor Student when Unreassigning Student: \(referenceData.students.studentsList[studentNum].studentName) from Tutor: \(tutorName)"
								errorMessage += logMessage + "\n"
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
								unreassignResult = false
							}
						}
					} else {
						unreassignResult = false
						logMessage = "ERROR: could not find Tutor: \(tutorName) in Tutors list when Unreassigning Student: \(referenceData.students.studentsList[studentNum].studentName)"
						errorMessage += logMessage + "\n"
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					}

				} else {
					unreassignResult = false
					logMessage = "WARNING: Student: \(studentName) can not be Unreassigned when status is not Reassigned\n"
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
				}
			}
		}
		return(unreassignResult, errorMessage)
	}
	
	// Unassign a set of one or more Students from a Tutor
	func unAssignTutorStudentSet(tutorStudentIndex: Set<Student.ID>, tutorNum: Int, referenceData: ReferenceData) async -> (Bool, String) {
		var unassignResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		
		for objectID in tutorStudentIndex {
			if let tutorStudentNum = referenceData.tutors.tutorsList[tutorNum].tutorStudents.firstIndex(where: {$0.id == objectID} ) {
				
				let tutorName = referenceData.tutors.tutorsList[tutorNum].tutorName
				
				let studentName = referenceData.tutors.tutorsList[tutorNum].tutorStudents[tutorStudentNum].studentName
				let studentKey = referenceData.tutors.tutorsList[tutorNum].tutorStudents[tutorStudentNum].studentKey
				let (studentFound, studentNum) = referenceData.students.findStudentByKey(studentKey: studentKey)
				if let studentNum {
					let studentStatus = referenceData.students.studentsList[studentNum].studentStatus
					if studentStatus == .StudentAssigned || studentStatus == .StudentReassigned {
						let studentKey = referenceData.tutors.tutorsList[tutorNum].tutorStudents[tutorStudentNum].studentKey
						
						logMessage = "INFO: Unassigning Tutor Student: \(studentName) from Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
						print(logMessage)
						await AppLogger.shared.log(logMessage, newLine: true)
						
						let (studentFoundFlag, studentNum) = referenceData.students.findStudentByKey(studentKey: studentKey)
						
						guard studentFoundFlag, let studentNum else {
							unassignResult = false
							logMessage = "ERROR: Could not find Student: \(studentName) with key \(studentKey) in Reference Data when unassigning from Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
							errorMessage += logMessage + "\n"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
							continue
						}
						
						// Pre-flight optimistic lock check before anything is changed or saved
						if let conflictMessage = await referenceData.preflightLockCheck(tutorID: referenceData.tutors.tutorsList[tutorNum].id) {
							unassignResult = false
							logMessage = conflictMessage
							errorMessage += logMessage + "\n"
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
							continue
						}
						
						if studentStatus == .StudentAssigned {
							referenceData.students.studentsList[studentNum].unAssignTutor()
						} else {		// StudentStatus is Reassigned
							await referenceData.students.studentsList[studentNum].unReassignTutor(tutorName: tutorName)
						}
						
						let saveStudentResult = await referenceData.students.saveStudentData()
						if saveStudentResult {
							
							unassignResult = await referenceData.tutors.tutorsList[tutorNum].removeTutorStudent(studentKey: studentKey)
							if unassignResult {
								let saveTutorResult = await referenceData.tutors.saveTutorData()                    // increased Student count
								if !saveTutorResult {
									logMessage = "ERROR: Could not save Tutor data when unassigning Student: \(studentName) from Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
									errorMessage += logMessage + "\n"
									unassignResult = false
									print(logMessage)
									await AppLogger.shared.log(logMessage, level: .error)
								} else {
									logMessage = "INFO: \(studentName) unassigned from Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName); Tutor data saved."
									print(logMessage)
									await AppLogger.shared.log(logMessage)
								}
							} else {
								logMessage = "ERROR: Could not remove Student: \(studentName) from Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName) Tutor Details sheet"
								errorMessage += logMessage + "\n"
								unassignResult = false
								print(logMessage)
								await AppLogger.shared.log(logMessage, level: .error)
							}
						} else {
							logMessage = "ERROR: Could not save Student data when unassigning Student: \(studentName) from Tutor: \(referenceData.tutors.tutorsList[tutorNum].tutorName)"
							errorMessage += logMessage + "\n"
							unassignResult = false
							print(logMessage)
							await AppLogger.shared.log(logMessage, level: .error)
						}
					} else {
						logMessage = "WARNING: Could not Unassign Student: \(studentName) from Tutor: \(tutorName) as Status not Assigned\n"
						errorMessage += logMessage + "\n"
						print(logMessage)
						unassignResult = false
						await AppLogger.shared.log(logMessage, level: .warning)
					}
				} else {
				
					logMessage = "ERROR: Student: \(studentName) not found in Tutor Students for Tutor: \(tutorName) when unassigning Student from Tutor"
					errorMessage += logMessage + "\n"
					await AppLogger.shared.log(logMessage, level: .error)
					unassignResult = false
					continue
				}
			}
		}
		return(unassignResult, errorMessage)
	}
	
	// Suspend a set of one or more Students
	func suspendStudentSet(studentIndex: Set<Student.ID>, referenceData: ReferenceData) async -> (Bool, String) {
		var suspendResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		
		for objectID in studentIndex {
			if let studentNum = referenceData.students.studentsList.firstIndex(where: {$0.id == objectID} ) {
				
				logMessage = "INFO: Suspending Student: \(referenceData.students.studentsList[studentNum].studentName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				if let conflictMessage = await referenceData.preflightReferenceDataLockCheck() {
					suspendResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					continue
				}
				
				if referenceData.students.studentsList[studentNum].studentStatus == .StudentUnassigned {
					referenceData.students.studentsList[studentNum].suspendStudent()
					let saveStudentResult = await referenceData.students.saveStudentData()
					if !saveStudentResult {
						logMessage = "ERROR: could not save Student data when suspending Student: \(referenceData.students.studentsList[studentNum].studentName)"
						errorMessage += logMessage + "\n"
						suspendResult = false
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
					} else {
						logMessage = "INFO: Student: \(referenceData.students.studentsList[studentNum].studentName) suspended"
						await AppLogger.shared.log(logMessage, level: .info)
					}
				} else {
					logMessage = "WARNING: Student: \(referenceData.students.studentsList[studentNum].studentName) can not be Suspended when Status is \(referenceData.students.studentsList[studentNum].studentStatus)\n"
					errorMessage += logMessage + "\n"
					suspendResult = false
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
				}
			}
		}
		return(suspendResult, errorMessage)
	}
	
	// Unsuspend a set of one or more Students
	func unSuspendStudentSet(studentIndex: Set<Student.ID>, referenceData: ReferenceData) async -> (Bool, String) {
		var unsuspendResult: Bool = true
		var logMessage: String = ""
		var errorMessage: String = ""
		
		for objectID in studentIndex {
			if let studentNum = referenceData.students.studentsList.firstIndex(where: {$0.id == objectID} ) {
				
				logMessage = "INFO: Unsuspending Student: \(referenceData.students.studentsList[studentNum].studentName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, newLine: true)
				
				// Pre-flight optimistic lock check before anything is changed or saved
				if let conflictMessage = await referenceData.preflightReferenceDataLockCheck() {
					unsuspendResult = false
					logMessage = conflictMessage
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					continue
				}
				
				if referenceData.students.studentsList[studentNum].studentStatus == .StudentSuspended {
					referenceData.students.studentsList[studentNum].unsuspendStudent()
					let saveStudentResult = await referenceData.students.saveStudentData()
					if !saveStudentResult {
						logMessage = "ERROR: could not save Student data when unsuspending Student: \(referenceData.students.studentsList[studentNum].studentName)"
						errorMessage += logMessage + "\n"
						unsuspendResult = false
						print(logMessage)
						await AppLogger.shared.log(logMessage, level: .error)
						
					}
				} else {
					unsuspendResult = false
					logMessage = "WARNING: Student: \(referenceData.students.studentsList[studentNum].studentName) not Suspended as Status is \(referenceData.students.studentsList[studentNum].studentStatus)\n"
					errorMessage += logMessage + "\n"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .warning)
				}
			}
		}
		return(unsuspendResult, errorMessage)
	}
}
