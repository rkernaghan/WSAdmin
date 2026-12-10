//
//  DataCounts.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-10.
//

import Foundation

// This object contains the data and functions to track counts about Tutors, Students, Serivces and Locations and other data about the system.  Counts are used to read and write data to the Reference Data sheet to set range values.
//
@MainActor class DataCounts {
	var totalStudents: Int = 0			// Total Students in the system
	var activeStudents: Int = 0			// Active (Status not Deleted or Suspended)
	var highestStudentKey: Int = 0			// Highest unique key number for the Students
	var totalTutors: Int = 0			// Total Tutors in the system
	var activeTutors: Int = 0			// Active (Status not Deleted or Suspended)
	var highestTutorKey: Int = 0			// Highest unique key number for the Tutors
	var totalServices: Int = 0
	var activeServices: Int = 0
	var highestServiceKey: Int = 0
	var totalLocations: Int = 0
	var activeLocations: Int = 0
	var highestLocationKey: Int = 0
	var highestInvoiceNumber: Int = 0		// Highest invoice number already used, used for billing
	var accountCode: String = ""			// Accunting code for invoices, used for billing
	var isDataCountsLoaded: Bool
	
	init() {
		isDataCountsLoaded = false
	}
	
	func increaseTotalStudentCount() {
		totalStudents += 1
		activeStudents += 1
		highestStudentKey += 1
	}

	func increaseActiveStudentCount() {
		activeStudents += 1
	}
	
	func decreaseActiveStudentCount() {
		activeStudents -= 1
	}
	
	func increaseTotalTutorCount() {
		totalTutors += 1
		activeTutors += 1
		highestTutorKey += 1
	}
	
	func increaseActiveTutorCount() {
		activeTutors += 1
	}
	
	func decreaseActiveTutorCount() {
		activeTutors -= 1
	}
	
	func increaseTotalServiceCount() {
		totalServices += 1
		activeServices += 1
		highestServiceKey += 1
	}
	
	func increaseActiveServiceCount() {
		activeServices += 1
	}
	
	func decreaseActiveServiceCount() {
		activeServices -= 1
	}
	
	func increaseTotalLocationCount() {
		totalLocations += 1
		highestLocationKey += 1
	}

	func increaseActiveLocationCount() {
		activeLocations += 1
	}
	
	func decreaseActiveLocationCount() {
		activeLocations -= 1
	}
	
	func increaseHighestInvoiceNumber() {
		highestInvoiceNumber += 1
		
	}
	
	// fetchDataCounts reads in the system Data Counts (counts of Student, Service, Tutor and Location data values) from the referencedata Google sheet and stores them in the DataCounts instance.
	func fetchDataCounts(referenceData: ReferenceData) async -> Bool {
		var completionFlag: Bool = true
		var sheetCells = [[String]]()
		var sheetData: SheetData?
		var logMessage: String
		
		// Read in the Data Counts from the Reference Data spreadsheet
		
		do {
			sheetData = try await readSheetCells(fileID: referenceDataFileID, range: PgmConstants.dataCountRange, logNote: "Data Counts from Ref data", trackVersion: true )
			if let sheetData = sheetData {
				sheetCells = sheetData.values
				// Build the Billed Tutors list for the month from the data read in
				if sheetCells.count > 0 {
					loadDataCountRows(sheetCells: sheetCells)
				} else {
					logMessage = "ERROR: Could not read Data Counts from Reference spreadsheet in fetchDataCounts"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
					completionFlag = false
				}
			} else {
				completionFlag = false
			}
			
		} catch {
			completionFlag = false
			logMessage = "ERROR: Could not read Data Counts from Reference spreadsheet in fetchDataCounts"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
		}
		
		return(completionFlag)
	}
	
	// loadDataCountRows takes a sheetCells array of data count values and loads them into the Data Counts instance
	func loadDataCountRows(sheetCells: [[String]] ) {
		
		self.totalStudents = Int(sheetCells[PgmConstants.dataCountTotalStudentsRow][PgmConstants.dataCountTotalStudentsCol]) ?? 0
		self.activeStudents = Int(sheetCells[PgmConstants.dataCountActiveStudentsRow][PgmConstants.dataCountActiveStudentsCol]) ?? 0
		self.highestStudentKey = Int(sheetCells[PgmConstants.dataCountHighestStudentKeyRow][PgmConstants.dataCountHighestStudentKeyCol]) ?? 0
		self.totalTutors = Int(sheetCells[PgmConstants.dataCountTotalTutorsRow][PgmConstants.dataCountTotalTutorsCol]) ?? 0
		self.activeTutors = Int(sheetCells[PgmConstants.dataCountActiveTutorsRow][PgmConstants.dataCountActiveTutorsCol]) ?? 0
		self.highestTutorKey = Int(sheetCells[PgmConstants.dataCountHighestTutorKeyRow][PgmConstants.dataCountHighestTutorKeyCol]) ?? 0
		self.totalServices = Int(sheetCells[PgmConstants.dataCountTotalServicesRow][PgmConstants.dataCountTotalServicesCol]) ?? 0
		self.activeServices = Int(sheetCells[PgmConstants.dataCountActiveServicesRow][PgmConstants.dataCountActiveServicesCol]) ?? 0
		self.highestServiceKey = Int(sheetCells[PgmConstants.dataCountHighestServiceKeyRow][PgmConstants.dataCountHighestServiceKeyCol]) ?? 0
		self.totalLocations = Int(sheetCells[PgmConstants.dataCountTotalLocationsRow][PgmConstants.dataCountTotalLocationsCol]) ?? 0
		self.activeLocations = Int(sheetCells[PgmConstants.dataCountActiveLocationsRow][PgmConstants.dataCountActiveLocationsCol]) ?? 0
		self.highestLocationKey = Int(sheetCells[PgmConstants.dataCountHighestLocationKeyRow][PgmConstants.dataCountHighestLocationKeyCol]) ?? 0
		self.highestInvoiceNumber =  Int(sheetCells[PgmConstants.dataCountHighestInvoiceNumberRow][PgmConstants.dataCountHighestInvoiceNumberCol]) ?? 0
		self.accountCode = sheetCells[PgmConstants.dataCountAccountCodeRow][PgmConstants.dataCountAccountCodeCol]
		self.isDataCountsLoaded = true
	}
	
	// saveDataCounts would save the current data count values from the Data Counts instance and write them back to the referenceData Google sheets
	func saveDataCounts() async -> Bool {
		var completionFlag: Bool = true
		var logMessage: String
		
		// Write the Data Counts to the Reference Data spreadsheet
		let updateValues = unloadDataCountRows()
		
		let range = PgmConstants.dataCountRange
		do {
			let result = try await writeSheetCells(fileID: referenceDataFileID, range: range, values: updateValues, logNote: "Ref Data Counts")
			if !result {
				completionFlag = false
				logMessage = "ERROR: Saving Data Count rows failed in saveDataCounts"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
			}
		} catch {
			logMessage = "ERROR: Saving Data Count rows failed in saveDataCounts"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			completionFlag = false
		}
		
		return(completionFlag)
	}

	// unloadDataCoutRows takes the data counts data from the Data Counts instance and stores them in an updateValues array in preparation for saving to the referenceData sheet
	func unloadDataCountRows() -> [[String]] {
		
		var updateValues = [[String]]()
		
		updateValues.insert([String(totalStudents)], at: PgmConstants.dataCountTotalStudentsRow)
		updateValues.insert([String(activeStudents)], at: PgmConstants.dataCountActiveStudentsRow)
		updateValues.insert([String(highestStudentKey)], at: PgmConstants.dataCountHighestStudentKeyRow)
		updateValues.insert([String(totalTutors)], at: PgmConstants.dataCountTotalTutorsRow)
		updateValues.insert([String(activeTutors)], at: PgmConstants.dataCountActiveTutorsRow)
		updateValues.insert([String(highestTutorKey)], at: PgmConstants.dataCountHighestTutorKeyRow)
		updateValues.insert([String(totalServices)], at: PgmConstants.dataCountTotalServicesRow)
		updateValues.insert([String(activeServices)], at: PgmConstants.dataCountActiveServicesRow)
		updateValues.insert([String(highestServiceKey)], at: PgmConstants.dataCountHighestServiceKeyRow)
		updateValues.insert([String(totalLocations)], at: PgmConstants.dataCountTotalLocationsRow)
		updateValues.insert([String(activeLocations)], at: PgmConstants.dataCountActiveLocationsRow)
		updateValues.insert([String(highestLocationKey)], at: PgmConstants.dataCountHighestLocationKeyRow)
		updateValues.insert([String(highestInvoiceNumber)], at: PgmConstants.dataCountHighestInvoiceNumberRow)
		
		return(updateValues)
	}
    
}
