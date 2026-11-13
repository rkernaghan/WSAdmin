//
//  DataMgmtView.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-09-02.
//
import Foundation
import SwiftUI

struct Option: Hashable {
	let title: String
	let imageName: String
}

class FileData {
//    var fileID: String = " "
	var testTutorBillingFile: String = " "
	var testStudentBillingFile: String = " "
    
	var prodTutorBillingFile: String = " "
	var prodStudentBillingFile: String = " "
	}

@MainActor
class ReferenceData {
	var tutors = TutorsList()
	var students = StudentsList()
	var services = ServicesList()
	var locations = LocationsList()
	var dataCounts = DataCounts()
}

struct DataMgmtView: View {

	@Binding var path: NavigationPath
	
	@Environment(RefDataVM.self) var refDataVM: RefDataVM
	@Environment(StudentMgmtVM.self) var studentMgmtVM: StudentMgmtVM
	@Environment(TutorMgmtVM.self) var tutorMgmtVM: TutorMgmtVM
	@Environment(SystemVM.self) var systemVM: SystemVM

	var fileIDs = FileData()
	var dataCounts = DataCounts()
	@State private var detailsFlag: Bool = false
	@State private var refDataFlag: Bool = false
	@State private var templateFlag: Bool = false
	
	@State var referenceData = ReferenceData()
	@State private var showAlert: Bool = false
	@State private var buttonErrorMsg: String = " "
	@State private var statusMessage: String = ""
    
	var body: some View {
		
		VStack {
			SideView(referenceData: referenceData, statusMessage: $statusMessage, path: $path)
				.frame(minWidth: 100, minHeight: 140)
			
				.onAppear(perform: {
					Task {
						do {
							(detailsFlag, tutorDetailsFileID) = try await getFileID(fileName: runMode.tutorDetailsFileName)
							if detailsFlag {
							
								(refDataFlag, referenceDataFileID) = try await getFileID(fileName: runMode.referenceDataFileName)
								if refDataFlag {
									(templateFlag, timesheetTemplateFileID) = try await getFileID(fileName: runMode.timesheetTemplateFileName)
									if templateFlag {
										studentBillingFileNamePrefix = runMode.studentBillingFileNamePrefix
										tutorBillingFileNamePrefix = runMode.tutorBillingFileNamePrefix
									
										let loadResult = await refDataVM.loadReferenceData(referenceData: referenceData)
										if !loadResult {
											showAlert.toggle()
											buttonErrorMsg = "ERROR: Unable to load Reference Data - Restart program"
											await AppLogger.shared.log(buttonErrorMsg, level: .error)
										} else {
											let tutorCount = referenceData.tutors.tutorsList.count
											let studentCount = referenceData.students.studentsList.count
											let serviceCount = referenceData.services.servicesList.count
											let locationCount = referenceData.locations.locationsList.count
											statusMessage = "Reference Data Loaded: \(tutorCount) Tutors, \(studentCount) Students, \(serviceCount) Services, \(locationCount) Locations"
											await AppLogger.shared.log(statusMessage, level: .info)
										}
									} else {
										buttonErrorMsg = "ERROR: Unable to getFileID for \(runMode.timesheetTemplateFileName) - Restart program"
										await AppLogger.shared.log(buttonErrorMsg, level: .error)
										showAlert.toggle()
									}
								} else {
									buttonErrorMsg = "ERROR: Unable to getFileID for \(runMode.referenceDataFileName) - Restart program"
									await AppLogger.shared.log(buttonErrorMsg, level: .error)
									showAlert.toggle()
								}
							} else {
								buttonErrorMsg = "ERROR: Unable to getFileID for \(runMode.tutorDetailsFileName) - Restart program"
								await AppLogger.shared.log(buttonErrorMsg, level: .error)
								showAlert.toggle()
							}
						} catch {
							buttonErrorMsg = "ERROR: Unable to access Google Drive files - Restart program. \(error.localizedDescription)"
							await AppLogger.shared.log("\(buttonErrorMsg) (\(error))", level: .error)
							showAlert = true
						}
					}
				})
		}
		.alert(buttonErrorMsg, isPresented: $showAlert) {
			Button("OK", role: .cancel) { }
		}
			
	}
	
}

struct SideView: View {
	var referenceData: ReferenceData
	@Binding var statusMessage: String
	@Binding var path: NavigationPath
	
	@State private var showAlert: Bool = false
	@State private var buttonErrorMsg: String = " "
	@State private var showFinanceSummary: Bool = false
	@State private var showTutorAvailabilitySummary: Bool = false
	@State private var showDataIntegritySummary: Bool = false
	@State private var financeSummaryArray = [FinanceSummaryRow]()
	@State private var tutorAvailabilityArray = [TutorAvailabilityRow]()
	@State private var validationMessages = WindowMessages()
	
	@Environment(UserAuthVM.self) var userAuthVM: UserAuthVM
	@Environment(TutorMgmtVM.self) var tutorMgmtVM: TutorMgmtVM
	@Environment(SystemVM.self) var systemVM: SystemVM
	@Environment(FinanceSummaryVM.self) var financeSummaryVM: FinanceSummaryVM
	@Environment(BillingVM.self) var billingVM: BillingVM
	
	@State private var isFinanceSummaryProcessing = false				// To disable Finance Summary button when already processing
	@State private var isAvailabilitySummaryProcessing = false			// To disable Tutor Availability Summary button when already processing
	@State private var isSystemValidating = false					// To disable System Data Validation button when processing
	@State private var isSystemResetting = false					// To disable Reset Test Files Files button when processing
	@State private var isSystemBackingUp = false					// To disable Backup System button when processing
	@State private var creatingNewYearsFiles = false				// To disable Create New Years Files button when processing
	@State private var showNewYearConfirm = false					// To show the "is it early January?" confirmation pop-up
	@State private var updatingTimesheetFileIDs = false				// To disable Update Timesheet FileIDs button when processing
	
	var body: some View {
 
		List {
			Text(statusMessage)
			.padding()
			
			NavigationLink {
				TutorListView(referenceData: referenceData)
			} label: {
				Label("Tutors", systemImage: "person")
			}
                
			NavigationLink {
				StudentListView(referenceData: referenceData)
			} label: {
				Label("Students", systemImage: "graduationcap")
			}
                
			NavigationLink {
				ServiceListView(referenceData: referenceData)
			} label: {
				Label("Services", systemImage: "list.bullet")
			}
                
			NavigationLink {
				LocationListView(referenceData: referenceData)
			} label: {
				Label("Locations", systemImage: "building")
			}

			NavigationLink {
				BillingSelectionView(referenceData: referenceData, startingInvoiceNumber: referenceData.dataCounts.highestInvoiceNumber + 1, path: $path)
			} label: {
				Label("Billing", systemImage: "person")
			}
                
			NavigationLink {
				TutorView( updateTutorFlag: false, tutorNum: 0, originalTutorName: "", referenceData: referenceData, tutorName: "", tutorEmail: "", tutorPhone: "", maxStudents: 0, tutorType: .RegularTutor)
			} label: {
				Label("Add Tutor", systemImage: "person")
			}
                
			NavigationLink {
				StudentView(updateStudentFlag: false, originalStudentName: "", referenceData: referenceData, studentKey: "", studentName: "", contactFirstName: "", contactLastName: "", contactPhone: "",  contactAddress1: "", contactAddress2: "", contactCity: "", contactState: "", contactZipCode: "", contactEmail: "", location: "")
			} label: {
				Label("Add Student", systemImage: "graduationcap")
			}
                
			NavigationLink {
				ServiceView(updateServiceFlag: false, serviceNum: 0, originalTimesheetName: "", referenceData: referenceData, serviceKey: "", serviceCode: "", timesheetName: "", invoiceName: "", serviceType: .Special, billingType: .Fixed, serviceCount: 0, cost1: 0.0, cost2: 0.0, cost3: 0.0, price1: 0.0, price2: 0.0, price3: 0.0 )
			} label: {
				Label("Add Service", systemImage: "list.bullet")
			}
                
			NavigationLink {
				LocationView(updateLocationFlag: false, locationNum: 0, originalLocationName: "" , referenceData: referenceData, locationName: "")
			} label: {
				Label("Add Location", systemImage: "building")
			}
			
			Spacer()
			
			Button("Show CSV Files in Finder") {
				AppFolders.revealCSVFilesFolder()
			}
			
			Button("Show Log Files in Finder") {
				AppFolders.revealLogFilesFolder()
			}
			
			Button(action: {
				Task {
					statusMessage = " "
					isAvailabilitySummaryProcessing = true
					tutorAvailabilityArray = await tutorMgmtVM.buildTutorAvailabilityArray(referenceData: referenceData)
					isAvailabilitySummaryProcessing = false
					
					showTutorAvailabilitySummary = true
				}
			}) {
				if isAvailabilitySummaryProcessing {
					ProgressView()
				} else {
					Text("Tutor Availability Summary")
				}
			}
			.disabled(isAvailabilitySummaryProcessing)
			
			Button(action: {
				Task {
					statusMessage = " "
					isFinanceSummaryProcessing = true
					financeSummaryArray = await financeSummaryVM.buildFinanceSummary()
					isFinanceSummaryProcessing = false
					
					showFinanceSummary = true
				}
			}) {
				if isFinanceSummaryProcessing {
					ProgressView()
				} else {
					Text("Finance Summary")
				}
			}
			.disabled(isFinanceSummaryProcessing)
			
			
			Button(action: {
				Task {
					statusMessage = " "
					isSystemValidating = true
					await systemVM.validateSystem(referenceData: referenceData, validationMessages: validationMessages)
					isSystemValidating = false
					showDataIntegritySummary = true
				}
			}) {
				if isSystemValidating {
					ProgressView()
				} else {
					Text("Validate System Data Integrity")
				}
			}
			.disabled(isSystemValidating)
	
			Button(action: {
				Task {
					statusMessage = " "
					isSystemBackingUp = true
					let backupFlag = await systemVM.backupSystem()
					isSystemBackingUp = false
					if backupFlag {
						statusMessage = "Backup Successful"
					} else {
						statusMessage = "Backup Failed"
					}
				}
			} ) {
				if isSystemBackingUp {
					ProgressView()
				} else {
					Text("Backup System")
				}
			}
			.disabled(isSystemBackingUp)
			
			Spacer()
			
			Button(action: {
				showNewYearConfirm = true
			} ) {
				if creatingNewYearsFiles {
					ProgressView()
				} else {
					Text("Create New Years Files (in early January)")
				}
			}
			.disabled(creatingNewYearsFiles)
			.alert("Create New Year Files?", isPresented: $showNewYearConfirm) {
				Button("Cancel", role: .cancel) { }
				Button("Proceed") {
					Task {
						statusMessage = " "
						creatingNewYearsFiles = true
						do {
							let (generateResult, generateMessage) = try await systemVM.generateNewYearFiles(referenceData: referenceData)
							creatingNewYearsFiles = false

							if !generateResult {
								showAlert.toggle()
								buttonErrorMsg = generateMessage
							} else {
								statusMessage = "Files Generated For New Year"
							}
						} catch {
							creatingNewYearsFiles = false
							buttonErrorMsg = "ERROR: Unable to generate New Year files. \(error.localizedDescription)"
							await AppLogger.shared.log("\(buttonErrorMsg) (\(error))", level: .error)
							showAlert = true
						}
					}
				}
			} message: {
				Text("This should only be run in early January. Please confirm that it is currently early January before proceeding.")
			}
			
			Button(action: {
				Task {
					statusMessage = " "
					isSystemResetting = true
					let (generationFlag, generationMessage)  = await systemVM.resetTestFiles()
					isSystemResetting = false
					if generationFlag {
						statusMessage = "Test File Initialization Successful"
					} else {
						statusMessage = generationMessage
					}
				}
			} ) {
				if isSystemResetting {
					ProgressView()
				} else {
					Text("Reset & Initialize Test Files")
				}
			}
			.disabled(isSystemBackingUp)
			
			Button("Update Tutor Details Timesheet File IDs") {
				Task {
					statusMessage = " "
					let (updateResult, updateMessage) = await systemVM.updateTutorDetailsTimesheetFileIDs(referenceData: referenceData)
					if !updateResult {
						showAlert.toggle()
						buttonErrorMsg = updateMessage
					} else {
						statusMessage = "Updated of Timesheet File IDs in Tutor Details sheets Successful"
					}
				}
			}
			
			Button(action: {
				Task {
					statusMessage = " "
					updatingTimesheetFileIDs = true
					let (generateResult, generateMessage) = await systemVM.updateTimesheetFileIDs(referenceData: referenceData)
					updatingTimesheetFileIDs = false
					
					if !generateResult {
						showAlert.toggle()
						buttonErrorMsg = generateMessage
					} else {
						statusMessage = "Tutor Details FileIDs updated in Timesheets"
					}
				}
			} ) {
				if updatingTimesheetFileIDs {
					ProgressView()
				} else {
					Text("Update Tutor Details FileIDs in Timesheets")
				}
			}
			.disabled(updatingTimesheetFileIDs)
			
			Button("Update Student Last Billed Dates") {
				Task {
					statusMessage = " "
					let (updateResult, updateMessage) = await billingVM.updateStudentLastBilledDates(referenceData: referenceData, showBillingDiagnostics: false, showEachSession: false)
					if !updateResult {
						showAlert.toggle()
						buttonErrorMsg = updateMessage
					} else {
						statusMessage = "Student Last Billed Dates Updated Successful"
					}
				}
			}
			
			Button("Generate Client List CSV File") {
				Task {
					statusMessage = " "
					let (generationFlag, generationMessage)  = await billingVM.generateClientList(referenceData: referenceData)
					if generationFlag {
						statusMessage = "Client List CSV Generation Successful"
					} else {
						statusMessage = generationMessage
					}
				}
			}
			
			NavigationLink {
				ValidationMonthSelectionView(referenceData: referenceData)
			} label: {
				Label("Validate Month", systemImage: "person")
				
			}
			
			Button(action: {
				userAuthVM.signOut()
				//                dismiss() }) {
			}) {
				Text("Sign Out")
			}
                
		}
		
//            	.listStyle(SidebarListStyle())
		.navigationTitle("Main Menu")
            
		
		.alert(buttonErrorMsg, isPresented: $showAlert) {
			Button("OK", role: .cancel) { }
		}
		.navigationDestination(isPresented: $showFinanceSummary) {
			FinanceSummary(financeSummaryArray: financeSummaryArray)
		}
		.navigationDestination(isPresented: $showTutorAvailabilitySummary) {
			TutorAvailabilityView(tutorAvailabilityArray: tutorAvailabilityArray)
		}
		.navigationDestination(isPresented: $showDataIntegritySummary) {
			ValidateDataIntegrityView(validationMessages: validationMessages, referenceData: referenceData)
		}
		.padding()
		.clipShape(RoundedRectangle(cornerRadius: 10))
	}
	

}


struct MainView: View {
	var referenceData: ReferenceData
	
	@Environment(RefDataVM.self) var refDataVM: RefDataVM
	
	var body: some View {
		
		Text(" Main View")
	}
}

// #Preview {
//	DataMgmtView(path: $path)
// }

