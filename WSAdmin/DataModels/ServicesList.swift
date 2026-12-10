//
//  ServicesList.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-04.
//

import Foundation

// This object contains the set of Service objects in the system
@MainActor @Observable class ServicesList {
	var servicesList = [Service]()			// An array of Services objects
	var isServiceDataLoaded: Bool			// Indicator as to whether the Service data has been read in from the ReferenceData sheet yet
	
	init() {
		isServiceDataLoaded = false
	}
	
	// This function finds a Service object in the Services List object array by Service key
	func findServiceByKey(serviceKey: String) -> (Bool, Int?) {
		
		if let index = servicesList.firstIndex(
			where: { $0.serviceKey == serviceKey }
		) {
			return (true, index)
		}
		return (false, nil)
	}
	
	// This function finds a Service object in the Services List object array by Timesheet (Service) name
	func findServiceByName(timesheetName: String) -> (Bool, Int?) {
		
		if let index = servicesList.firstIndex(
			where: { $0.serviceTimesheetName == timesheetName }
		) {
			return (true, index)
		}
		return (false, nil)
	
	}
	
	// This function adds a new Service to the Services List object array
	func addService(newService: Service, referenceData: ReferenceData) {
		self.servicesList.append(newService)
	}
  
	// This function reads the Services data from the Reference Data spreadsheet to populate the Services List object array
	func fetchServiceData(serviceCount: Int) async -> Bool {
		var completionFlag = true
		var logMessage: String
		
		var sheetCells = [[String]]()
		var sheetData: SheetData?
		
		// Read the Services data into a 2D array from the Reference Data spreadsheet
		if serviceCount > 0 {
			do {
				sheetData = try await readSheetCells(fileID: referenceDataFileID, range: PgmConstants.serviceRange + String(PgmConstants.serviceStartingRowNumber + serviceCount - 1), logNote: "Service rows from Ref data", trackVersion: true)
				// Build the Services List object array from the cells read into the 2D array
				if let sheetData = sheetData {
					sheetCells = sheetData.values
					loadServiceRows(serviceCount: serviceCount, sheetCells: sheetCells)
				} else {
					completionFlag = false
					logMessage = "Error: could not read Services Data from Reference Data spreadsheet"
					print(logMessage)
					await AppLogger.shared.log(logMessage, level: .error)
				}
			} catch {
				completionFlag = false
				logMessage = "Error: could not read Services Data from Reference Data spreadsheet"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
			}
			
		}
		return(completionFlag)
	}
    
	// This function takes a 2D of Service object attributes read from the Reference Data spreadsheet and populates the
	// Services List object array
	func loadServiceRows(serviceCount: Int, sheetCells: [[String]] ) {
		var serviceIndex = 0
		var rowNumber = 0
		// Loop through each row in the 2D array collecting the Service attributes
		while serviceIndex < serviceCount {
			
			let newServiceKey = sheetCells[rowNumber][PgmConstants.serviceKeyPosition]
			let newServiceCode = sheetCells[rowNumber][PgmConstants.serviceCodePosition]
			let newServiceTimesheetName = sheetCells[rowNumber][PgmConstants.serviceTimesheetNamePosition]
			let newServiceInvoiceName = sheetCells[rowNumber][PgmConstants.serviceInvoiceNamePosition]
			let newServiceType: ServiceTypeOption =  ServiceTypeOption(rawValue: sheetCells[rowNumber][PgmConstants.serviceTypePosition]) ?? .Special
			let newServiceBillingType: BillingTypeOption = BillingTypeOption(rawValue: sheetCells[rowNumber][PgmConstants.serviceBillingTypePosition]) ?? .Fixed
			let newServiceStatus: ServiceStatusOption = ServiceStatusOption(rawValue: sheetCells[rowNumber][PgmConstants.serviceStatusPosition]) ?? .ServiceAssigned
			let newServiceCount = Int(sheetCells[rowNumber][PgmConstants.serviceCountPosition]) ?? 0
			let newServiceCost1 = sheetDouble(sheetCells[rowNumber][PgmConstants.serviceCost1Position])
			let newServiceCost2 = sheetDouble(sheetCells[rowNumber][PgmConstants.serviceCost2Position])
			let newServiceCost3 = sheetDouble(sheetCells[rowNumber][PgmConstants.serviceCost3Position])
			let newServicePrice1 = sheetDouble(sheetCells[rowNumber][PgmConstants.servicePrice1Position])
			let newServicePrice2 = sheetDouble(sheetCells[rowNumber][PgmConstants.servicePrice2Position])
			let newServicePrice3 = sheetDouble(sheetCells[rowNumber][PgmConstants.servicePrice3Position])
			// Create a new Service object using the Service attributes from the 2D array
			let newService = Service(serviceKey: newServiceKey, serviceCode: newServiceCode, serviceTimesheetName: newServiceTimesheetName, serviceInvoiceName: newServiceInvoiceName, serviceType: newServiceType, serviceBillingType: newServiceBillingType, serviceStatus: newServiceStatus, serviceCount: newServiceCount, serviceCost1: newServiceCost1, serviceCost2: newServiceCost2, serviceCost3: newServiceCost3, servicePrice1: newServicePrice1, servicePrice2: newServicePrice2, servicePrice3: newServicePrice3)
			// Add the new Service object to the Services List object array
			self.servicesList.append(newService)
			serviceIndex += 1
			rowNumber += 1
		}
		
		self.isServiceDataLoaded = true
	}
	
	// This function saves the Services objects into the Reference Data spreadsheet
	func saveServiceData() async -> Bool {
		var completionFlag: Bool = true
		var logMessage: String
		
		// Create a 2D array of Services List object attributes
		let updateValues = unloadServiceRows()
		let count = updateValues.count
		let range = PgmConstants.serviceRange + String(PgmConstants.serviceStartingRowNumber + updateValues.count - 1)
		do {
			// Write the 2D array of Services attributes to the Reference Data spreadsheet
			let result = try await writeSheetCells(fileID: referenceDataFileID, range: range, values: updateValues, logNote: "Service Rows to Ref Data")
			if !result {
				completionFlag = false
				logMessage = "ERROR: Saving Services data rows failed"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
			}
		} catch {
			logMessage = "ERROR: Saving Services data rows failed"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			completionFlag = false
		}
		
		return(completionFlag)
	}
	
	
	// This function creates a 2D array of Service object attributes (one row per Service)
	func unloadServiceRows() -> [[String]] {
		
		var updateValues = [[String]]()
		
		var serviceNum = 0
		// Loop through each Service object in the Services List object array extracting the Service object attributes
		let serviceCount = self.servicesList.count
		while serviceNum < serviceCount {
			let serviceKey = servicesList[serviceNum].serviceKey
			let serviceCode = servicesList[serviceNum].serviceCode
			let serviceTimesheetName = servicesList[serviceNum].serviceTimesheetName
			let serviceInvoiceName = servicesList[serviceNum].serviceInvoiceName
			let serviceType =  String(describing: servicesList[serviceNum].serviceType.rawValue)
			let serviceBillingType = String(describing: servicesList[serviceNum].serviceBillingType.rawValue)
			let serviceStatus = String(describing: servicesList[serviceNum].serviceStatus.rawValue)
			let serviceCount = String(servicesList[serviceNum].serviceCount)
			let serviceCost1 = String(servicesList[serviceNum].serviceCost1.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let serviceCost2 = String(servicesList[serviceNum].serviceCost2.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let serviceCost3 = String(servicesList[serviceNum].serviceCost3.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let servicePrice1 = String(servicesList[serviceNum].servicePrice1.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let servicePrice2 = String(servicesList[serviceNum].servicePrice2.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			let servicePrice3 = String(servicesList[serviceNum].servicePrice3.formatted(.number.grouping(.never).precision(.fractionLength(2))))
			// Add the Service object attributes as a row in the 2D array of Services data
			updateValues.insert([serviceKey, serviceCode, serviceTimesheetName, serviceInvoiceName, serviceType, serviceBillingType, serviceStatus, serviceCount, serviceCost1, serviceCost2, serviceCost3, servicePrice1, servicePrice2, servicePrice3], at: serviceNum)
			serviceNum += 1
		}
		// Add a blank row to end in case this was a delete to eliminate last row from Reference Data spreadsheet
		updateValues.insert([" ", " ", " ", " ", " ", " ", " ", " ", " ", " ", " ", " ", " "," "], at: serviceNum)
		
		return(updateValues)
	}
	
}

