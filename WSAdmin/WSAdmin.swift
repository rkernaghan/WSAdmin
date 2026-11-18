//
//  WSAdmin.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-08-13.
//
import Foundation
import SwiftUI
import AppKit
import OSLog

struct PgmConstants {
	// Row and column position of Reference Data spreadsheet data
	static let dataCountTotalStudentsRow = 0
	static let dataCountTotalStudentsCol = 0
	static let dataCountActiveStudentsRow = 1
	static let dataCountActiveStudentsCol = 0
	static let dataCountHighestStudentKeyRow = 2
	static let dataCountHighestStudentKeyCol = 0
	static let dataCountTotalTutorsRow = 3
	static let dataCountTotalTutorsCol = 0
	static let dataCountActiveTutorsRow = 4
	static let dataCountActiveTutorsCol = 0
	static let dataCountHighestTutorKeyRow = 5
	static let dataCountHighestTutorKeyCol = 0
	static let dataCountTotalServicesRow = 6
	static let dataCountTotalServicesCol = 0
	static let dataCountActiveServicesRow = 7
	static let dataCountActiveServicesCol = 0
	static let dataCountHighestServiceKeyRow = 8
	static let dataCountHighestServiceKeyCol = 0
	static let dataCountTotalLocationsRow = 9
	static let dataCountTotalLocationsCol = 0
	static let dataCountActiveLocationsRow = 10
	static let dataCountActiveLocationsCol = 0
	static let dataCountHighestLocationKeyRow = 11
	static let dataCountHighestLocationKeyCol = 0
	static let dataCountHighestInvoiceNumberRow = 12
	static let dataCountHighestInvoiceNumberCol = 0
	static let dataCountAccountCodeRow = 13
	static let dataCountAccountCodeCol = 0
	
	static let tutorDataStudentCountRow = 3
	static let tutorDataStudentCountCol = 1
	static let tutorDataServiceCountRow = 4
	static let tutorDataServiceCountCol = 1
	
	static let testRefFileName = "ReferenceData - TEST"
	static let copyRefFileName = "ReferenceData - PROD COPY"
	static let prodRefFileName = "ReferenceData"
	static let dataCountRange = "Master!B2:B15"
	static let tutorRange = "Master!D2:R"
	static let studentRange = "Master!V3:AT"
	static let serviceRange = "Master!AX3:BK"
	static let locationRange = "Master!BO2:BT"
	
	static let tutorCountsRange = "!A1:B5"
	static let tutorStudentsRange = "!O3:T"
	static let tutorServicesRange = "!D3:M"
	static let tutorDataCountsRange = "!B4:B5"
	static let tutorDataTutorNameCell = "!B2:B2"
	static let tutorDataTimesheetFileIDRange = "!B3:B3"
	
	static let tutorDetailsTutorRange = "RefData!D2:G"
	
	static let tutorStartingRowNumber = 2
	static let tutorKeyPosition = 0
	static let tutorNamePosition = 1
	static let tutorEmailPosition = 2
	static let tutorPhonePosition = 3
	static let tutorTypePosition = 4
	static let tutorStatusPosition = 5
	static let tutorStartDatePosition = 6
	static let tutorEndDatePosition = 7
	static let tutorMaxStudentPosition = 8
	static let tutorStudentCountPosition = 9
	static let tutorServiceCountPosition = 10
	static let tutorSessionCountPosition = 11
	static let tutorTotalCostPosition = 12
	static let tutorTotalRevenuePosition = 13
	static let tutorTotalProfitPosition = 14
	
	static let tutorDataStudentsStartingRowNumber = 3
	static let tutorDataStudentKeyPosition = 0
	static let tutorDataStudentNamePosition = 1
	static let tutorDataStudentClientNamePosition = 2
	static let tutorDataStudentClientEmailPosition = 3
	static let tutorDataStudentClientPhonePosition = 4
	static let tutorDataStudentAssignedDatePosition = 5
	
	static let tutorDataServicesStartingRowNumber = 3
	static let tutorDataServiceKeyPosition = 0
	static let tutorDataServiceTimesheetNamePosition = 1
	static let tutorDataServiceInvoiceNamePosition = 2
	static let tutorDataServiceBillingTypePosition = 3
	static let tutorDataServiceCost1Position = 4
	static let tutorDataServiceCost2Position = 5
	static let tutorDataServiceCost3Position = 6
	static let tutorDataServicePrice1Position = 7
	static let tutorDataServicePrice2Position = 8
	static let tutorDataServicePrice3Position = 9
	
	static let studentStartingRowNumber = 3
	static let studentKeyPosition = 0
	static let studentNamePosition = 1
	static let studentContactFirstNamePosition = 2
	static let studentContactLastNamePosition = 3
	static let studentContactPhonePosition = 4
	static let studentContactEmailPosition = 5
	static let studentContactAddress1Position = 6
	static let studentContactAddress2Position = 7
	static let studentContactCityPosition = 8
	static let studentContactStatePosition = 9
	static let studentContactZipCodePosition = 10
	static let studentStartDatePosition = 11
	static let studentAssignedUnassignedDatePosition = 12
	static let studentLastBilledDatePosition = 13
	static let studentEndDatePosition = 14
	static let studentStatusPosition = 15
	static let studentCurrentTutorKeyPosition = 16
	static let studentCurrentTutorNamePosition = 17
	static let studentPreviousTutorKeyPosition = 18
	static let studentPreviousTutorNamePosition = 19
	static let studentLocationPosition = 20
	static let studentSessionsPosition = 21
	static let studentTotalCostPosition = 22
	static let studentTotalRevenuePosition = 23
	static let studentTotalProfitPosition = 24
	
	static let serviceStartingRowNumber = 3
	static let serviceKeyPosition = 0
	static let serviceCodePosition = 1
	static let serviceTimesheetNamePosition = 2
	static let serviceInvoiceNamePosition = 3
	static let serviceTypePosition = 4
	static let serviceBillingTypePosition = 5
	static let serviceStatusPosition = 6
	static let serviceCountPosition = 7
	static let serviceCost1Position = 8
	static let serviceCost2Position = 9
	static let serviceCost3Position = 10
	static let servicePrice1Position = 11
	static let servicePrice2Position = 12
	static let servicePrice3Position = 13
	
	static let locationStartingRowNumber = 2
	static let locationKeyPosition = 0
	static let locationNamePosition = 1
	static let locationMonthRevenuePosition = 2
	static let locationTotalRevenuePosition = 3
	static let locationStudentCountPosition = 4
	static let locationStatusPosition = 5
	
	//	static let monthNames = ["Jan", "Feb", "Mar", "April", "May", "June", "July", "Aug", "Sept", "Oct", "Nov", "Dec"]
	//	static let yearNames = ["2024","2025","2026","2027","2028","2029","2030","2031","2032","2032"]
	static let firstTimesheetRow = 5
	static let servicePrompt = "Choose Service"
	static let studentPrompt = "Choose Student"
	static let notePrompt = "Choose Note"
	
	static let tutorKeyPrefix = "T"
	static let studentKeyPrefix = "S"
	static let serviceBaseKeyPrefix = "B"
	static let serviceSpecialKeyPrefix = "X"
	static let locationKeyPrefix = "C"
	
	static let tutorDetailsTestFileName: String = "Tutor Details Data - TEST"
	static let tutorDetailsCopyFileName: String = "Tutor Details Data - PROD COPY"
	static let tutorDetailsProdFileName: String = "Tutor Details Data"
	static let referenceDataTestFileName: String = "ReferenceData - TEST"
	static let referenceDataCopyFileName: String = "ReferenceData - PROD COPY"
	static let referenceDataProdFileName: String = "ReferenceData"
	static let studentBillingTestFileNamePrefix: String = "Student Billing Summary - TEST "
	static let studentBillingCopyFileNamePrefix: String = "Student Billing Summary - PROD COPY "
	static let studentBillingProdFileNamePrefix: String = "Student Billing Summary "
	static let tutorBillingTestFileNamePrefix: String = "Tutor Billing Summary - TEST "
	static let tutorBillingCopyFileNamePrefix: String = "Tutor Billing Summary - PROD COPY "
	static let tutorBillingProdFileNamePrefix: String = "Tutor Billing Summary "
	
	static let initializationTestRefDataFileName: String = "ReferenceData - TEST (Initialization Version to Copy)"
	static let initializationTestDetailsFileName: String = "Tutor Details Data - TEST (Initialization Version to Copy)"
	static let initializationTestTutorBillingFile1Name: String = "Tutor Billing Summary - TEST 2025 (Initialization Version to Copy)"
	static let initializationTestTutorBillingFile2Name: String = "Tutor Billing Summary - TEST 2026 (Initialization Version to Copy)"
	static let initializationTestStudentBillingFile1Name: String = "Student Billing Summary - TEST 2025 (Initialization Version to Copy)"
	static let initializationTestStudentBillingFile2Name: String = "Student Billing Summary - TEST 2026 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName1A: String = "Timesheet 2025 Tutor 10 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName2A: String = "Timesheet 2025 Tutor 20 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName3A: String = "Timesheet 2025 Tutor 30 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName4A: String = "Timesheet 2025 Tutor 40 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName5A: String = "Timesheet 2025 Tutor 50 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName1B: String = "Timesheet 2026 Tutor 10 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName2B: String = "Timesheet 2026 Tutor 20 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName3B: String = "Timesheet 2026 Tutor 30 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName4B: String = "Timesheet 2026 Tutor 40 (Initialization Version to Copy)"
	static let initializationTestTimesheetFileName5B: String = "Timesheet 2026 Tutor 50 (Initialization Version to Copy)"
	static let tutorBillingTestFileName1: String = "Tutor Billing Summary - TEST 2025"
	static let tutorBillingTestFileName2: String = "Tutor Billing Summary - TEST 2026"
	static let studentBillingTestFileName1: String = "Student Billing Summary - TEST 2025"
	static let studentBillingTestFileName2: String = "Student Billing Summary - TEST 2026"
	static let timesheetTestFileName1A: String = "Timesheet 2025 Tutor 10"
	static let timesheetTestFileName2A: String = "Timesheet 2025 Tutor 20"
	static let timesheetTestFileName3A: String = "Timesheet 2025 Tutor 30"
	static let timesheetTestFileName4A: String = "Timesheet 2025 Tutor 40"
	static let timesheetTestFileName5A: String = "Timesheet 2025 Tutor 50"
	static let timesheetTestFileName1B: String = "Timesheet 2026 Tutor 10"
	static let timesheetTestFileName2B: String = "Timesheet 2026 Tutor 20"
	static let timesheetTestFileName3B: String = "Timesheet 2026 Tutor 30"
	static let timesheetTestFileName4B: String = "Timesheet 2026 Tutor 40"
	static let timesheetTestFileName5B: String = "Timesheet 2026 Tutor 50"
	
	static let testTimesheetFolderName: String = "WSAdmin Test Timesheets"
	static let productionTimesheetFolderName: String = "WSAdmin Production Timesheets"
	static let testFileFolderName: String = "WSAdmin Regression Testing"
	static let productionFileFolderName: String = "WSAdmin Production Files"
	
	static let timesheetTemplateTestFileName: String = "Template Timesheet - TEST"
	static let timesheetTemplateProdFileName: String = "Template Timesheet"
	static let billedTutorTemplateFileName: String = "Template Tutor Billing Summary year"
	static let billedStudentTemplateFileName: String = "Template Student Billing Summary year"
	
	static let tutorHeaderArray1 = ["TUTOR", " ", " ", "Service Key", "Timesheet Name", "Invoice Name", "Billing Type", "Cost 1", "Cost 2", "Cost 3", "Price 1", "Price 2", "Price 3", " ", "Student Key", "Student Name", "Client Name", "Client Email", "Client Phone","Assigned Date"]
	static let tutorHeaderArray2 = [" ", " ", " ", "B000", "-", " ", " ", " ", " ", " ", " ", " ", " ", " ", "S0000", "-"]
	static let tutorHeader1Range = "!A1:T2"
	static let tutorHeader1Array = [tutorHeaderArray1, tutorHeaderArray2]
	static let tutorHeader2Array = [["Student Count", "0"], ["Service Count", "0"],["Notes Count","=RefData!A1"]]
	static let tutorHeader2Range = "!A4:B6"
	static let tutorHeader3Range = "!A2:B3"
	
	static let timesheetSessionCountRow: Int = 2
	static let timesheetSessionCountCol: Int = 1
	static let timesheetFirstSessionRow: Int = 4
	static let timesheetStudentCol = 0
	static let timesheetDateCol = 1
	static let timesheetDurationCol = 2
	static let timesheetServiceCol = 3
	static let timesheetNotesCol = 4
	static let timesheetCostCol = 5
	static let timesheetClientNameCol = 6
	static let timesheetClientEmailCol = 7
	static let timesheetClientPhoneCol = 8
	static let timesheetHeaderRange = "!A1:I4"					// Header rows of Timesheet (includes number of billed sessions
	static let timesheetSessionCountLocationRow: Int = 2				// Cell B3
	static let timesheetSessionCountLocationCol: Int = 1
	static let timesheetHeaderRowCount = 4
	static let timesheetSessionRange = "!A5:I"
	//	static let timesheetDataRange = "!A1:I100"
	static let timesheetTutorNameCell = "RefData!A2:A2"
	static let timesheetDetailsFileIDCell = "RefData!H1:H1"
	static let timesheetAvailabilityDataRange = "Availability!A1:C10"
	static let timesheetMaxBlankRowCount: Int = 12					// The maximum number of blank rows within the sessions of a Timesheet before its an error
	
	static let studentBillingCountRange = "!A2:A2"
	static let studentBillingRange = "!A4:T"
	static let studentBillingStartRow = 4
	static let studentBillingStudentCol = 0
	static let studentBillingMonthSessionCol = 1					// Session count for the month for the student generated by bill generation (creating CSV file)
	static let studentBillingMonthCostCol = 2
	static let studentBillingMonthRevenueCol = 3
	static let studentBillingMonthProfitCol = 4					// Profit for the Student for the month generated by bill generation
	static let studentBillingTotalSessionCol = 5
	static let studentBillingTotalCostCol = 6
	static let studentBillingTotalRevenueCol = 7
	static let studentBillingTotalProfitCol = 8					// Total profit for the Student generated by bill generation
	static let studentBillingTutorCol = 9
	static let studentBillingStatusCol = 10
	static let studentValidatedMonthSessionCol = 12					// Session count for the month for the student computed by billing stats validation
	static let studentValidatedMonthCostCol = 13
	static let studentValidatedMonthRevenueCol = 14
	static let studentValidatedMonthProfitCol = 15					// Profit for the Student for the month computed by billing stats validation
	static let studentValidatedTotalSessionCol = 16
	static let studentValidatedTotalCostCol = 17
	static let studentValidatedTotalRevenueCol = 18
	static let studentValidatedTotalProfitCol = 19					// Total profit for the Student computed by billing stats validation
	
	static let tutorBillingCountRange = "!A2:A2"
	static let tutorBillingRange = "!A4:AK"
	static let tutorBillingStartRow = 4
	static let tutorBillingTutorCol = 0
	static let tutorBillingMonthSessionCol = 1
	static let tutorBillingMonthHoursCol: Int = 2
	static let tutorBillingMonthCostCol = 3
	static let tutorBillingMonthRevenueCol = 4
	static let tutorBillingMonthProfitCol = 5
	
	static let tutorBillingQ1SessionCol = 7
	static let tutorBillingQ1HoursCol: Int = 8
	static let tutorBillingQ1CostCol = 9
	static let tutorBillingQ1RevenueCol = 10
	static let tutorBillingQ1ProfitCol = 11
	
	static let tutorBillingQ2SessionCol = 13
	static let tutorBillingQ2HoursCol: Int = 14
	static let tutorBillingQ2CostCol = 15
	static let tutorBillingQ2RevenueCol = 16
	static let tutorBillingQ2ProfitCol = 17
	
	static let tutorBillingQ3SessionCol = 19
	static let tutorBillingQ3HoursCol: Int = 20
	static let tutorBillingQ3CostCol = 21
	static let tutorBillingQ3RevenueCol = 22
	static let tutorBillingQ3ProfitCol = 23
	
	static let tutorBillingQ4SessionCol = 25
	static let tutorBillingQ4HoursCol: Int = 26
	static let tutorBillingQ4CostCol = 27
	static let tutorBillingQ4RevenueCol = 28
	static let tutorBillingQ4ProfitCol = 29
	
	static let tutorBillingTotalSessionCol = 31
	static let tutorBillingTotalHoursCol: Int = 32
	static let tutorBillingTotalCostCol = 33
	static let tutorBillingTotalRevenueCol = 34
	static let tutorBillingTotalProfitCol = 35
	static let tutorBillingStatusCol = 36
	
	static let termsString: String = "14 days"
	static let taxCodeString: String = "N"
	static let csvSeperator: String = ","
	static let crlf: String = "\r\n"
	
	static let csvXeroInvoiceHeader: String = "*InvoiceNumber,*ContactName,EmailAddress,POAddressLine1,POAddressLine2,POCity,PORegion,POPostalCode,Reference,*InvoiceDate,*DueDate,InventoryItemCode,*Description,*Quantity,*UnitAmount,*AccountCode,*TaxType,BrandingTheme"
	static let csvClientListHeader: String = "First Name,Last Name,EMAIL,Phone,ZIP"
	
	static let stephenEmail: String = "stephen.kernaghan@gmail.com"
	static let writeSeattleEmail: String = "info@writeseattle.com"
	static let russellEmail: String = "rskernaghan@gmail.com"
	
	static let systemStartMonthIndex = 6
	static let systemStartYearIndex = 0
	static let maxReadAttempts: Int = 4		// Maximum times to try Google Sheet read API calls
	static let maxWriteAttempts: Int = 4		// Maximum times to try Google Sheet write API calls
	static let maxSheetAttempts: Int = 4		// Maximum times to try Google API calls other than for Sheet reads and writes
}


// Defines the type of a Service
enum ServiceTypeOption: String, CaseIterable, Identifiable {
	case Base = "Base"
	case Special = "Special"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .Base:
//				return "Base"		// Base Services apply to all Tutors and new Base Services are added to all Tutors
//			case .Special:
//				return "Special"	// Special Services are assigned to individual Tutors
//		}
//	}
}

// enum BillingTypeOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum BillingTypeOption: String, CaseIterable, Identifiable {
	case Fixed = "Fixed"
	case Variable = "Variable"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .Fixed:
//				return "Fixed"		// Fixed cost regardless of tutoring session duration
//			case .Variable:
//				return "Variable"	// Cost is pro-rated based on the number of minutes
//		}
//	}
}

// enum StudentTypeOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum StudentTypeOption: String, CaseIterable, Identifiable  {
	case Minor = "Minor"
	case Adult = "Adult"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .Minor:
//				return "Minor"
//			case .Adult:
//				return "Adult"
//		}
//	}
}

// enum StudentStatusOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum StudentStatusOption: String, CaseIterable, Identifiable {
	case StudentUnassigned = "Unassigned"
	case StudentAssigned = "Assigned"
	case StudentSuspended = "Suspended"
	case StudentDeleted = "Deleted"
	case StudentReassigned = "Reassigned"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .StudentUnassigned:
//				return "Unassigned"
//			case .StudentAssigned:
//				return "Assigned"
//			case .StudentSuspended:
//				return "Suspended"
//			case .StudentDeleted:
//				return "Deleted"
//		}
//	}
}

//enum StudentBillingStatusOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum StudentBillingStatusOption: String, CaseIterable, Identifiable {
	case BilledStudentActive = "Active"
	case BilledStudentDeleted = "Deleted"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .BilledStudentActive:
//				return "Active"
//			case .BilledStudentDeleted:
//				return "Deleted"
//		}
//	}
}

// enum TutorTypeOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum TutorTypeOption: String, CaseIterable, Identifiable {
	case RegularTutor = "Regular"
	case SpecialistTutor = "Specialist"
	
	var id: Self { self }
}

// enum TutorStatusOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum TutorStatusOption: String, CaseIterable, Identifiable {
	case TutorUnassigned = "Unassigned"
	case TutorAssigned = "Assigned"
	case TutorSuspended = "Suspended"
	case TutorDeleted = "Deleted"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .TutorUnassigned:
//				return "Unassigned"
//			case .TutorAssigned:
//				return "Assigned"
//			case .TutorSuspended:
//				return "Suspended"
//			case .TutorDeleted:
//				return "Deleted"
//		}
//	}
}

// enum TutorBillingStatusOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum TutorBillingStatusOption:  String, CaseIterable, Identifiable  {
	case BilledTutorActive = "Active"
	case BilledTutorDeleted = "Deleted"
	
	var id: Self { self }
//
//	var description: String {
//
//		switch self {
//			case .BilledTutorActive:
//				return "Active"
//			case .BilledTutorDeleted:
//				return "Deleted"
//		}
//	}
}


// enum ServiceStatusOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum ServiceStatusOption: String, CaseIterable, Identifiable {
	case ServiceUnassigned = "Unassigned"
	case ServiceAssigned = "Assigned"
	case ServiceDeleted = "Deleted"
	case ServiceSuspended = "Suspended"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .ServiceUnassigned:
//				return "Unassigned"
//			case .ServiceAssigned:
//				return "Assigned"
//			case .ServiceDeleted:
//				return "Deleted"
//			case .ServiceSuspended:
//				return "Suspended"
//		}
//	}
}

// enum LocationStatusOption: String, CaseIterable, Identifiable, CustomStringConvertible {
enum LocationStatusOption: String, CaseIterable, Identifiable {
	case LocationDeleted = "Deleted"
	case LocationActive = "Active"
	
	var id: Self { self }
	
//	var description: String {
		
//		switch self {
//			case .LocationDeleted:
//				return "Deleted"
//			case .LocationActive:
//				return "Active"
//		}
//	}
}

enum MonthSelector: String, CaseIterable, Identifiable, CustomStringConvertible {
	case January
	case February
	case March
	case April
	case May
	case June
	case July
	case August
	case September
	case October
	case November
	case December
	
	var id: Self { self }
	
	var description: String {
		
		switch self {
			case .January:
				return "Jan"
			case .February:
				return "Feb"
			case .March:
				return "Mar"
			case .April:
				return "April"
			case .May:
				return "May"
			case .June:
				return "June"
			case .July:
				return "July"
			case .August:
				return "Aug"
			case .September:
				return "Sept"
			case .October:
				return "Oct"
			case .November:
				return "Nov"
			case .December:
				return "Dec"
		}
	}
}

enum RunMode {
	case prod, copy, test
	
	/// The Reference Data spreadsheet name for this run mode.
	var referenceDataFileName: String {
		switch self {
			case .prod:
				return PgmConstants.referenceDataProdFileName
			case .copy:
				return PgmConstants.referenceDataCopyFileName
			case .test:
				return PgmConstants.referenceDataTestFileName
		}
	}
	
	/// The Tutor Details spreadsheet name for this run mode.
	var tutorDetailsFileName: String {
		switch self {
			case .prod:
				return PgmConstants.tutorDetailsProdFileName
			case .copy:
				return PgmConstants.tutorDetailsCopyFileName
			case .test:
				return PgmConstants.tutorDetailsTestFileName
		}
	}
		
	var studentBillingFileNamePrefix: String {
		switch self {
			case .prod:
				return PgmConstants.studentBillingProdFileNamePrefix
			case .copy:
				return PgmConstants.studentBillingCopyFileNamePrefix
			case .test:
				return PgmConstants.studentBillingTestFileNamePrefix
			}
		}
		
	var tutorBillingFileNamePrefix: String {
		switch self {
			case .prod:
				return PgmConstants.tutorBillingProdFileNamePrefix
			case .copy:
				return PgmConstants.tutorBillingCopyFileNamePrefix
			case .test:
				return PgmConstants.tutorBillingTestFileNamePrefix
			}
		}
	var timesheetTemplateFileName: String {
		switch self {
			case .prod:
				return PgmConstants.timesheetTemplateProdFileName
			case .copy:
				return PgmConstants.timesheetTemplateProdFileName
			case .test:
				return PgmConstants.timesheetTemplateTestFileName
		}
	}
	var fileFolderLocation: String {
		switch self {
			case .prod:
				return PgmConstants.productionFileFolderName
			case .copy:
				return PgmConstants.testFileFolderName
			case .test:
				return PgmConstants.testFileFolderName
		}
	}

	var timesheetFolderLocation: String {
		switch self {
			case .prod:
				return PgmConstants.productionTimesheetFolderName
			case .copy:
				return PgmConstants.testTimesheetFolderName
			case .test:
				return PgmConstants.testTimesheetFolderName
		}
	}

	}


struct SheetData: Decodable {
	let range: String
	let majorDimension: String
	let values: [[String]]
	
	enum CodingKeys: String, CodingKey {
		case range, majorDimension, values
	}
	
	// The Google Sheets API omits the "values" key entirely when the requested range contains no data
	// (for example an empty sheet or a tutor with no students yet), so treat a missing key as no rows.
	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		range = try container.decode(String.self, forKey: .range)
		majorDimension = try container.decodeIfPresent(String.self, forKey: .majorDimension) ?? "ROWS"
		values = try container.decodeIfPresent([[String]].self, forKey: .values) ?? []
	}
}


let monthArray = ["Jan", "Feb", "Mar", "April", "May", "June", "July", "Aug", "Sept", "Oct", "Nov", "Dec"]
let yearArray = ["2024", "2025", "2026", "2027", "2028", "2029", "2030", "2031"]
let yearNumbersArray = [2024, 2025, 2026, 2027, 2028, 2029, 2030, 2031]
 

@MainActor var studentBillingFileNamePrefix: String = ""
@MainActor var tutorBillingFileNamePrefix: String = ""
@MainActor var referenceDataFileID: String = ""
@MainActor var tutorDetailsFileID: String = ""
@MainActor var timesheetTemplateFileID: String = ""



let runMode: RunMode = .prod		 // "PROD" for production data files, "COPY" for a copy of Prod, anything else (e.g. "TEST") for the test data files

// Writes a final log message and uploads the log to Google Drive before the app quits
final class WSAdminAppDelegate: NSObject, NSApplicationDelegate {
	// Closing the last window quits the app, so the shutdown message below is always written
	func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
		true
	}
	
	func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
		// Hold off terminating until the async log write and Drive sync finish (bounded by a timeout)
		Task {
			await AppLogger.shared.log("INFO: WSAdmin shutting down", level: .info, newLine: true)
			await withTaskGroup(of: Void.self) { group in
				group.addTask { await AppLogger.shared.syncToGoogleDrive() }
				group.addTask { try? await Task.sleep(nanoseconds: 5_000_000_000) }	// don't hang the quit if Drive is slow
				await group.next()
				group.cancelAll()
			}
			NSApp.reply(toApplicationShouldTerminate: true)
		}
		return .terminateLater
	}
}

@main
struct WSAdmin: App {
	@NSApplicationDelegateAdaptor(WSAdminAppDelegate.self) var appDelegate
	let systemVM = SystemVM()
	let logger = Logger()
	
	var body: some Scene {
		
		WindowGroup {
			ContentView()
		}
		.environment(systemVM)
	}
}
