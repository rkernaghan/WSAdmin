//
//  TutorsList.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-04.
//

import Foundation

// The TutorsList object contains an array of Tutor objects and the functions to manage the array
//
@MainActor @Observable class TutorsList {
	var tutorsList = [Tutor]()				// Array of Tutor objects
	var isTutorDataLoaded: Bool				// Indicator as to whether the Tutor data has been read in from the ReferenceData sheet yet
	
	init() {
		isTutorDataLoaded = false
	}
	
	// This function finds a Tutor object in the Tutors List object array by Tutor key
	func findTutorByKey(tutorKey: String) -> (Bool, Int?) {
		
		if let index = tutorsList.firstIndex(
			where: { $0.tutorKey == tutorKey }
		) {
			return (true, index)
		}
		return (false, nil)
	}
	
	// This function finds a Tutor object in the Tutors List object array by Tutor name
	func findTutorByName(tutorName: String) -> (Bool, Int?) {
		
		if let index = tutorsList.firstIndex(
			where: { $0.tutorName == tutorName }
		) {
			return (true, index)
		}
		return (false, nil)
	}
	
	// This function adds a new Tutor object to the Tutors List object array
	func addTutor(newTutor: Tutor) {
		self.tutorsList.append(newTutor)
	}
	
	// This function reads the Tutor data from the Reference Data spreadsheet into the Tutors List object array.  It does not read in the Tutor's
	// Students or Services.
	func fetchTutorData(tutorCount: Int) async -> Bool {
		var completionFlag: Bool = true
		var logMessage: String
		
		var sheetCells = [[String]]()
		var sheetData: SheetData?
		
		if tutorCount > 0 {
			do {
				// Read the Tutor data from the Reference Data spreadsheet into a 2D array of data (one row per Tutor)
				sheetData = try await readSheetCells(fileID: referenceDataFileID, range: PgmConstants.tutorRange + String(PgmConstants.tutorStartingRowNumber + tutorCount - 1), logNote: "Tutor rows from Ref data", trackVersion: true)
				// Build the Tutors List object array from the cells read into the 2D array
				if let sheetData = sheetData {
					sheetCells = sheetData.values
					completionFlag = await loadTutorRows(tutorCount: tutorCount, sheetCells: sheetCells)
				} else {
					completionFlag = false
					logMessage = "ERROR: Could not read in Tutor data from ReferenceData spreadsheet"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				}
			} catch {
				logMessage = "ERROR: Could not read in Tutor data from ReferenceData spreadsheet"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
				completionFlag = false
			}
			
		}
		return(completionFlag)
	}
	
	//
	// This function takes a 2 dimensional array of Tutor data, read from the ReferenceData spreadsheet, and
	// populates the Tutors List object array
	//
	func loadTutorRows(tutorCount: Int, sheetCells: [[String]] ) async -> Bool {
		var completionFlag: Bool = true
		
		print("\n** Starting Load Tutor Data **")
		var tutorIndex = 0
		var rowNumber = 0
		// Loop through each row in the 2D Tutor data array.  Each row contains the data for one Tutor
		while tutorIndex < tutorCount && completionFlag {
			
			let newTutorKey = sheetCells[rowNumber][PgmConstants.tutorKeyPosition]
			let newTutorName = sheetCells[rowNumber][PgmConstants.tutorNamePosition]
			let newTutorEmail = sheetCells[rowNumber][PgmConstants.tutorEmailPosition]
			let newTutorPhone = sheetCells[rowNumber][PgmConstants.tutorPhonePosition]
			let newTutorType: TutorTypeOption = TutorTypeOption(rawValue: sheetCells[rowNumber][PgmConstants.tutorTypePosition]) ?? .RegularTutor
			let newTutorStatus: TutorStatusOption = TutorStatusOption(rawValue: sheetCells[rowNumber][PgmConstants.tutorStatusPosition]) ?? .TutorAssigned
			let newTutorStartDateString = sheetCells[rowNumber][PgmConstants.tutorStartDatePosition]
			let newTutorEndDateString = sheetCells[rowNumber][PgmConstants.tutorEndDatePosition]
			let newTutorMaxStudents = Int(sheetCells[rowNumber][PgmConstants.tutorMaxStudentPosition]) ?? 0
			let newTutorStudentCount = Int(sheetCells[rowNumber][PgmConstants.tutorStudentCountPosition]) ?? 0
			let newTutorServiceCount = Int(sheetCells[rowNumber][PgmConstants.tutorServiceCountPosition]) ?? 0
			let newTutorTotalSessions = Int(sheetCells[rowNumber][PgmConstants.tutorSessionCountPosition]) ?? 0
			let newTutorCost = sheetDouble(sheetCells[rowNumber][PgmConstants.tutorTotalCostPosition])
			let newTutorRevenue = sheetDouble(sheetCells[rowNumber][PgmConstants.tutorTotalRevenuePosition])
			let newTutorProfit = sheetDouble(sheetCells[rowNumber][PgmConstants.tutorTotalProfitPosition])
			// Create a new Tutor object
			let newTutor = Tutor(tutorKey: newTutorKey, tutorName: newTutorName, tutorEmail: newTutorEmail, tutorPhone: newTutorPhone, tutorType: newTutorType,tutorStatus: newTutorStatus, tutorStartDate: newTutorStartDateString, tutorEndDate: newTutorEndDateString, tutorMaxStudents: newTutorMaxStudents, tutorStudentCount: newTutorStudentCount, tutorServiceCount: newTutorServiceCount, tutorTotalSessions: newTutorTotalSessions, tutorTotalCost: newTutorCost, tutorTotalRevenue: newTutorRevenue, tutorTotalProfit: newTutorProfit, timesheetFileID: "")
			// Add the new Tutor object to the Tutors List object array
			self.tutorsList.append(newTutor)
			
			print("Loaded Tutor: \(newTutorName)")
			
			tutorIndex += 1
			rowNumber += 1
		}
		print("** Loaded Base Tutor Data for \(tutorIndex) Tutors - Tutor Loading Complete **\n")
		self.isTutorDataLoaded = true
		
		return(completionFlag)
	}
	
	//
	// This function saves the Tutors List object array data back to the ReferenceData spreadsheet.
	// It returns a success/fail boolean.  There will always be at least one (blank) row.
	//
	func saveTutorData() async -> Bool {
		var result: Bool = true
		var logMessage: String
		
		// Create a 2D array of Tutor data from the Tutors List object array
		let updateValues = unloadTutorRows()
		// Write the 2D array back to the Reference Data spreadsheet
//		let count = updateValues.count
		let range = PgmConstants.tutorRange + String(PgmConstants.tutorStartingRowNumber + updateValues.count - 1)
		do {
			result = try await writeSheetCells(fileID: referenceDataFileID, range: range, values: updateValues, logNote: "Tutor Rows to Ref Data")
		} catch {
			logMessage = "ERROR: Saving Tutor Data rows failed"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			result = false
		}
		
		return(result)
	}

	//
	// This function saves the Tutor name and emails in the Tutor Details RefData sheet to be used for Tutors to authenticate
	// in the WSTutor app.
	//
	func saveWSTutorData() async -> Bool {
		var result: Bool = true
		var logMessage: String
		
		// Create a 2D array of Tutor data from the Tutors List object array
		let updateValues = unloadTutorWSTutorRows()
		// Write the 2D array back to the Reference Data spreadsheet
		//		let count = updateValues.count
		let range = PgmConstants.tutorDetailsTutorRange + String(updateValues.count + 1)
		do {
			result = try await writeSheetCells(fileID: tutorDetailsFileID, range: range, values: updateValues, logNote: "Tutor Details Name/EMail rows")
		} catch {
			logMessage = "ERROR: Saving Tutor Details Name/Email rows failed"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			result = false
		}
		
		return(result)
	}
	
	
	//
	// This function takes the attributes for each Tutor object in the Tutors List object array and copies them to a 2 dimensional array, which it returns,
	// for saving to the ReferenceData spreadsheet
	//
	func unloadTutorRows() -> [[String]] {
		
		var updateValues = [[String]]()
		// Loop through each Tutor copying the attributes to a 2D array
		var tutorNum = 0
		let tutorCount = self.tutorsList.count
		while tutorNum < tutorCount {
			let tutorKey = tutorsList[tutorNum].tutorKey
			let tutorName = tutorsList[tutorNum].tutorName
			let tutorPhone = tutorsList[tutorNum].tutorPhone
			let tutorEmail = tutorsList[tutorNum].tutorEmail
			let tutorType = String(describing: tutorsList[tutorNum].tutorType.rawValue)
			let tutorStatus = String(describing: tutorsList[tutorNum].tutorStatus.rawValue)
			let tutorStartDate = tutorsList[tutorNum].tutorStartDate
			let tutorEndDate = tutorsList[tutorNum].tutorEndDate
			let tutorMaxStudents = String(tutorsList[tutorNum].tutorMaxStudents)
			let tutorTotalStudents = String(tutorsList[tutorNum].tutorStudentCount)
			let tutorTotalServices = String(tutorsList[tutorNum].tutorServiceCount)
			let tutorTotalSessions = String(tutorsList[tutorNum].tutorTotalSessions)
			let tutorTotalCost = String(tutorsList[tutorNum].tutorTotalCost.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let tutorTotalRevenue = String(tutorsList[tutorNum].tutorTotalRevenue.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let tutorTotalProfit = String(tutorsList[tutorNum].tutorTotalProfit.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			// Add a new row to the 2D array containing the Tutor object attributes
			updateValues.insert([tutorKey, tutorName, tutorEmail, tutorPhone, tutorType, tutorStatus, tutorStartDate, tutorEndDate, tutorMaxStudents, tutorTotalStudents, tutorTotalServices, tutorTotalSessions, tutorTotalCost, tutorTotalRevenue, tutorTotalProfit], at: tutorNum)
			tutorNum += 1
		}
		// Add a blank row to end in case this was a delete to eliminate last row from Reference Data spreadsheet
		updateValues.insert([" ", " ", " ", " "," ", " ", " ", " "," ", " ", " ", " "," ", " ", " "], at: tutorNum)
		
		return( updateValues)
	}

	//
	// This function takes the attributes for each Tutor object in the Tutors List object array and copies them to a 2 dimensional array, which it returns,
	// for saving to the ReferenceData spreadsheet
	//
	func unloadTutorWSTutorRows() -> [[String]] {
		
		var updateValues = [[String]]()
		// Loop through each Tutor copying the attributes to a 2D array
		var tutorNum = 0
		let tutorCount = self.tutorsList.count
		while tutorNum < tutorCount {
			let tutorKey = tutorsList[tutorNum].tutorKey
			let tutorName = tutorsList[tutorNum].tutorName
			let tutorEmail = tutorsList[tutorNum].tutorEmail
			let tutorStatus = String(describing: tutorsList[tutorNum].tutorStatus.rawValue)

			// Add a new row to the 2D array containing the Tutor object attributes
			updateValues.insert([tutorKey, tutorName, tutorEmail, tutorStatus], at: tutorNum)
			tutorNum += 1
		}
		// Add a blank row to end in case this was a delete to eliminate last row from Reference Data spreadsheet
		updateValues.insert([" ", " ", " ", " "], at: tutorNum)
		
		return( updateValues)
	}
}


