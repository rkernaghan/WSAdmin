//
//  StudentsList.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-04.
//

import Foundation

// This object is the set of Students object in the system and the functions to manage that set
@MainActor @Observable class StudentsList {
	var studentsList = [Student]()			// An array of Student objects
	var isStudentDataLoaded: Bool			// Indicator as to whether the Service data has been read in from the ReferenceData sheet yet
	
	init() {
		isStudentDataLoaded = false
	}
	
	// This function finds a Student object in the Students List object array by Student key
	func findStudentByKey(studentKey: String) -> (Bool, Int?) {
		
		if let index = studentsList.firstIndex(
			where: { $0.studentKey == studentKey }
		) {
			return (true, index)
		}
		return (false, nil)
	}
	
	// This function finds a Student object in the Students List object array by Student name
	func findStudentByName(studentName: String) -> (Bool, Int?) {
		
		if let index = studentsList.firstIndex(
			where: { $0.studentName == studentName }
		) {
			return (true, index)
		}
		return (false, nil)
	}

	
	// This function creates a new Student object and adds it to the Students List object array.
	@MainActor func addNewStudent(studentName: String, contactFirstName: String, contactLastName: String, contactEmail: String, contactPhone: String,  contactAddress1: String, contactAddress2: String, contactCity: String, contactState: String, contactZipCode: String, location: String, referenceData: ReferenceData) {
		
		let newStudentKey = PgmConstants.studentKeyPrefix + String(format: "%04d", referenceData.dataCounts.highestStudentKey + 1)
		let dateFormatter = DateFormatter()
		dateFormatter.locale = Locale(identifier: "en_US_POSIX")
		dateFormatter.dateFormat = "yyyy/MM/dd"
		let startDate = dateFormatter.string(from: Date())
		// Create new Student object
		let newStudent = Student(studentKey: newStudentKey, studentName: studentName, studentContactFirstName: contactFirstName, studentContactLastName: contactLastName, studentContactPhone: contactPhone, studentContactEmail: contactEmail, studentContactAddress1: contactAddress1, studentContactAddress2: contactAddress2, studentContactCity: contactCity, studentContactState: contactState, studentContactZipCode: contactZipCode, studentStartDate: startDate, studentAssignedUnassignedDate: " ", studentLastBilledDate: " ", studentEndDate: " ", studentStatus: .StudentUnassigned, studentCurrentTutorKey: " ", studentCurrentTutorName: " ", studentPreviousTutorKey: " ", studentPreviousTutorName: " ", studentLocation: location, studentSessions: 0, studentTotalCost: 0.0, studentTotalRevenue: 0.0, studentTotalProfit: 0.0)
		// Add new Student object to Students List object array
		self.studentsList.append(newStudent)
		//Sort Student list alphabetically
		self.studentsList.sort { $0.studentName < $1.studentName }
	}
    
	// This function reads all the Students into a temporary 2D array from the Reference Data spreadsheet.  It then processes the 2D array and populates
	// the Students List object array
	func fetchStudentData(studentCount: Int) async -> Bool {
		var completionFlag: Bool = true
		var logMessage: String
		
		var sheetCells = [[String]]()
		var sheetData: SheetData?
		
		if studentCount > 0 {
			do {
				// Read in the Student data from the Reference Data spreadsheet to a temporary 2D array
				sheetData = try await readSheetCells(fileID: referenceDataFileID, range: PgmConstants.studentRange + String(PgmConstants.studentStartingRowNumber + studentCount - 1), logNote: "Student Rows from Ref data", trackVersion: true )
				// Build the Students List object array from the cells read into the 2D array
				if let sheetData = sheetData {
					sheetCells = sheetData.values
					loadStudentRows(studentCount: studentCount, sheetCells: sheetCells)
					//Sort Student list alphabetically
					self.studentsList.sort { $0.studentName < $1.studentName }
				} else {
					completionFlag = false
					logMessage = "ERROR: could not read Student Data from ReferenceData spreadsheet"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				}
			} catch {
				completionFlag = false
				logMessage = "ERROR: could not read Student Data from ReferenceData spreadsheet"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
			}
		}
		return(completionFlag)
	}
	
	// This function saves the Students List object data back to the Reference Data spreadsheet.
	func saveStudentData() async -> Bool {
		var completionFlag: Bool = true
		var logMessage: String
		
		// Put the Students List object array into a temporary 2D array (one row per Student)
		let updateValues = unloadStudentRows()
		let count = updateValues.count
		let range = PgmConstants.studentRange + String(PgmConstants.studentStartingRowNumber + count - 1)
		do {
			// Write the 2D array of Student data to the Reference Data spreadsheet
			let result = try await writeSheetCells(fileID: referenceDataFileID, range: range, values: updateValues, logNote: "Student Rows to Ref Data")
			if !result {
				logMessage = "Error: Saving Student Data rows failed"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
				completionFlag = false
			}
		} catch {
			logMessage = "Error: Saving Student Data rows failed"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			completionFlag = false
		}
		
		return(completionFlag)
	}
	
	// This function takes a 2D array of all Student data and populates the Students List object array
	func loadStudentRows(studentCount: Int, sheetCells: [[String]] ) {
		
		let dateFormatter = DateFormatter()
		dateFormatter.locale = Locale(identifier: "en_US_POSIX")
		dateFormatter.dateFormat = "yyyy/MM/dd"
		
		var studentIndex = 0
		var rowNumber = 0
		// Loop through each row in the array
		while studentIndex < studentCount {
			// Create a new Student object with each column of the 2D array
			let newStudentKey = sheetCells[rowNumber][PgmConstants.studentKeyPosition]
			let newStudentName = sheetCells[rowNumber][PgmConstants.studentNamePosition]
			let newContactFirstName = sheetCells[rowNumber][PgmConstants.studentContactFirstNamePosition]
			let newContactLastName = sheetCells[rowNumber][PgmConstants.studentContactLastNamePosition]
			let newContactPhone = sheetCells[rowNumber][PgmConstants.studentContactPhonePosition]
			let newContactEmail = sheetCells[rowNumber][PgmConstants.studentContactEmailPosition]
			let newContactAddress1 = sheetCells[rowNumber][PgmConstants.studentContactAddress1Position]
			let newContactAddress2 = sheetCells[rowNumber][PgmConstants.studentContactAddress2Position]
			let newContactState = sheetCells[rowNumber][PgmConstants.studentContactStatePosition]
			let newContactCity = sheetCells[rowNumber][PgmConstants.studentContactCityPosition]
			let newContactZipCode = sheetCells[rowNumber][PgmConstants.studentContactZipCodePosition]

			let newStudentStartDateString = sheetCells[rowNumber][PgmConstants.studentStartDatePosition]
			let newStudentAssignedUnassignedDateString = sheetCells[rowNumber][PgmConstants.studentAssignedUnassignedDatePosition]
			let newStudentLastBilledDateString = sheetCells[rowNumber][PgmConstants.studentLastBilledDatePosition]
			let newStudentEndDateString = sheetCells[rowNumber][PgmConstants.studentEndDatePosition]
			let newStudentStatus: StudentStatusOption = StudentStatusOption(rawValue: sheetCells[rowNumber][PgmConstants.studentStatusPosition]) ?? .StudentAssigned
			let newStudentCurrentTutorKey = sheetCells[rowNumber][PgmConstants.studentCurrentTutorKeyPosition]
			let newStudentCurrentTutorName = sheetCells[rowNumber][PgmConstants.studentCurrentTutorNamePosition]
			let newStudentPreviousTutorKey = sheetCells[rowNumber][PgmConstants.studentPreviousTutorKeyPosition]
			let newStudentPreviousTutorName = sheetCells[rowNumber][PgmConstants.studentPreviousTutorNamePosition]
			let newStudentLocation = sheetCells[rowNumber][PgmConstants.studentLocationPosition]
			let newStudentTotalSessions = Int(sheetCells[rowNumber][PgmConstants.studentSessionsPosition]) ?? 0
			let newStudentCost = sheetDouble(sheetCells[rowNumber][PgmConstants.studentTotalCostPosition])
			let newStudentRevenue = sheetDouble(sheetCells[rowNumber][PgmConstants.studentTotalRevenuePosition])
			let newStudentProfit = sheetDouble(sheetCells[rowNumber][PgmConstants.studentTotalProfitPosition])
			
			// Create the new Student object
			let newStudent = Student(studentKey: newStudentKey, studentName: newStudentName, studentContactFirstName: newContactFirstName, studentContactLastName: newContactLastName, studentContactPhone: newContactPhone, studentContactEmail: newContactEmail, studentContactAddress1: newContactAddress1, studentContactAddress2: newContactAddress2, studentContactCity: newContactCity, studentContactState: newContactState, studentContactZipCode: newContactZipCode, studentStartDate: newStudentStartDateString, studentAssignedUnassignedDate: newStudentAssignedUnassignedDateString, studentLastBilledDate: newStudentLastBilledDateString, studentEndDate: newStudentEndDateString, studentStatus: newStudentStatus, studentCurrentTutorKey: newStudentCurrentTutorKey, studentCurrentTutorName: newStudentCurrentTutorName, studentPreviousTutorKey: newStudentPreviousTutorKey, studentPreviousTutorName: newStudentPreviousTutorName, studentLocation: newStudentLocation, studentSessions: newStudentTotalSessions, studentTotalCost: newStudentCost, studentTotalRevenue: newStudentRevenue, studentTotalProfit: newStudentProfit)
			// Add the new Student object to the Students List array
			self.studentsList.append(newStudent)
			
			studentIndex += 1
			rowNumber += 1
		}
		// When all rows have been processed, set the Flag that all Student data has been loaded
		self.isStudentDataLoaded = true

	}
	
	// This function takes the Students List object array and creates a 2D array of all the Student object data
	func unloadStudentRows() -> [[String]] {
		
		var updateValues = [[String]]()
		var studentNum = 0
		let studentCount = self.studentsList.count
		// Loop through each Student Object and extract the attributes
		while studentNum < studentCount {
			let studentKey = studentsList[studentNum].studentKey
			let studentName = studentsList[studentNum].studentName
			let studentContactFirstName = studentsList[studentNum].studentContactFirstName
			let studentContactLastName = studentsList[studentNum].studentContactLastName
			let studentContactPhone = studentsList[studentNum].studentContactPhone
			let studentContactEmail = studentsList[studentNum].studentContactEmail
			let studentContactAddress1 = studentsList[studentNum].studentContactAddress1
			let studentContactAddress2 = studentsList[studentNum].studentContactAddress2
			let studentContactCity = studentsList[studentNum].studentContactCity
			let studentContactState = studentsList[studentNum].studentContactState
			let studentContactZipCode = studentsList[studentNum].studentContactZipCode
	
			let studentStartDate = studentsList[studentNum].studentStartDate
			let studentAssignedUnassignedDate = studentsList[studentNum].studentAssignedUnassignedDate
			let studentLastBilledDate = studentsList[studentNum].studentLastBilledDate
			let studentEndDate = studentsList[studentNum].studentEndDate
			let studentStatus = String(describing: studentsList[studentNum].studentStatus.rawValue)
			let studentCurrentTutorKey = studentsList[studentNum].studentCurrentTutorKey
			let studentCurrentTutorName = studentsList[studentNum].studentCurrentTutorName
			let studentPreviousTutorKey = studentsList[studentNum].studentPreviousTutorKey
			let studentPreviousTutorName = studentsList[studentNum].studentPreviousTutorName
			let studentLocation = studentsList[studentNum].studentLocation
			let studentSessions = String(studentsList[studentNum].studentSessions)
			let studentTotalCost = String(studentsList[studentNum].studentTotalCost.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let studentTotalRevenue = String(studentsList[studentNum].studentTotalRevenue.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let studentTotalProfit = String(studentsList[studentNum].studentTotalProfit.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			
			// Add the Student object data to the 2D array
			updateValues.insert([studentKey, studentName, studentContactFirstName, studentContactLastName, studentContactPhone, studentContactEmail, studentContactAddress1, studentContactAddress2, studentContactCity, studentContactState, studentContactZipCode, studentStartDate, studentAssignedUnassignedDate, studentLastBilledDate, studentEndDate, studentStatus, studentCurrentTutorKey, studentCurrentTutorName,studentPreviousTutorKey, studentPreviousTutorName, studentLocation, studentSessions, studentTotalCost, studentTotalRevenue, studentTotalProfit], at: studentNum)
			studentNum += 1
		}
		// Add a blank row to end in case this was a delete to eliminate last row from Reference Data spreadsheet
		updateValues.insert([" ", " ", " ", " "," ", " ", " ", " "," ", " ", " ", " "," ", " ", " ", " ", " ", " ", " ", " ", " "], at: studentNum)
		return( updateValues)
	}
	
}
