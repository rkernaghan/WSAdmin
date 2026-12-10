//
//  FinanceSummaryVM.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-12-10.
//
import Foundation

@MainActor
@Observable class FinanceSummaryVM {
	
	// This function builds a summary of business finance data by month using the Tutor Billing sheets for each year. It displays and sums sessions, revenue, cost, profit, billing tutors, etc.
	func buildFinanceSummary() async -> [FinanceSummaryRow] {
		
		var financeMessage: String
		
		// Initialize the running totals to 0
		var financeSummaryArray = [FinanceSummaryRow]()
		
		var monthSessionTotal = 0
		var monthCostTotal: Double = 0.0
		var monthRevenueTotal: Double = 0.0
		var monthProfitTotal: Double = 0.0
		
		var yearSessionTotal = 0
		var yearCostTotal: Double = 0.0
		var yearRevenueTotal: Double = 0.0
		var yearProfitTotal: Double = 0.0

		var totalSessionTotal = 0
		var totalCostTotal: Double = 0.0
		var totalRevenueTotal: Double = 0.0
		var totalProfitTotal: Double = 0.0
		
		var billedMonthTutors: Int = 0
		var activeMonthTutors: Int = 0
		var billedMonthStudents: Int = 0
		
		var monthIndex = PgmConstants.systemStartMonthIndex + 1	// Start one month after system start month as August 2024 only Stephen and Jesse were billed with this system
		let yearIndex = PgmConstants.systemStartYearIndex
		var yearNum = yearNumbersArray[yearIndex] 		// Set year number to 2024
		var displayYearNum = String(yearNum)			// year num to display so year number doesn't have to be displayed each month
		let date = Date()
		let calendar = Calendar.current
		let currentYearNum = calendar.component(.year, from: date)
		let currentMonthNum = calendar.component(.month, from: date)
		var monthCount: Int = 0
		var monthProfitChange: String = " "
		var financeSummaryRowNumber: Int = 0			// Finance Summary array index
		
		// Loop through each year since system started
		while yearNum <= currentYearNum {
			// Get the Google Drive File ID for the Billed Tutor spreadsheet for the year
			let tutorBillingFileName = tutorBillingFileNamePrefix + String(yearNum)
			do {
				let (tutorFileFound, tutorBillingFileID) = try await getFileID(fileName: tutorBillingFileName)
				let (studentFileFound, studentBillingFileID) = try await getFileID(fileName: studentBillingFileNamePrefix + String(yearNum))
				
				if tutorFileFound && studentFileFound {
					// Loop through each Tutor Billing Month in the year
					if yearNum == currentYearNum {
						monthCount = currentMonthNum - 1	//assume current month not yet billed
					} else {
						monthCount = 12
					}
					while monthIndex < monthCount {
						// Get the Billed Tutor spreadsheet for the month
						let monthName = monthArray[monthIndex]
						let tutorBillingMonth = TutorBillingMonth(monthName: monthName)
						
						// Get the fileID of the Billed Tutor spreadsheet for the year containing the month's Billed Tutor data
						let readResult = await tutorBillingMonth.getTutorBillingMonth(monthName: monthName, tutorBillingFileID: tutorBillingFileID, loadValidatedData: false)
						if !readResult {
							financeMessage = "ERROR: Could not load Tutor Billing Data for Month: \(monthName)"
							print(financeMessage)
							await AppLogger.shared.log(financeMessage, level: .error)
						} else {
							
							// Get the fileID of the Billed Student spreadsheet for the year containing the month's Billed Student data
							let studentBillingMonth = StudentBillingMonth(monthName: monthName)
							let readResult = await studentBillingMonth.getStudentBillingMonth(monthName: monthName, studentBillingFileID: studentBillingFileID, loadValidatedData: false)
							if !readResult {
								financeMessage = "ERROR: Could not load Student Billing Data for Month: \(monthName)"
								print(financeMessage)
								await AppLogger.shared.log(financeMessage, level: .error)
							} else {
								
								// For each Tutor Billing Month in the year, count the total number of active Tutors and the total number who had at least one billing session
								
								// Get the number of sessions, total cost, revenue and profit for the month
								
								var tutorNum = 0
								let tutorCount = tutorBillingMonth.tutorBillingRows.count
								while tutorNum < tutorCount {
									if tutorBillingMonth.tutorBillingRows[tutorNum].totalBilledSessions > 0 {
										//								if tutorBillingMonth.tutorBillingRows[tutorNum].monthBillingSessions > 0 {
										monthSessionTotal += tutorBillingMonth.tutorBillingRows[tutorNum].monthBilledSessions
										monthCostTotal += tutorBillingMonth.tutorBillingRows[tutorNum].monthBilledCost
										monthRevenueTotal += tutorBillingMonth.tutorBillingRows[tutorNum].monthBilledRevenue
										monthProfitTotal += tutorBillingMonth.tutorBillingRows[tutorNum].monthBilledProfit
									}
									
									if tutorBillingMonth.tutorBillingRows[tutorNum].monthBilledSessions > 0 {
										billedMonthTutors += 1
									}
									
									if tutorBillingMonth.tutorBillingRows[tutorNum].tutorBillingStatus == .BilledTutorActive {
										activeMonthTutors += 1
									}
									tutorNum += 1
									
								}
								
								// Get the Billed Student sheet for the month
								
								// Count the number of Students who had sessions that month
								var studentNum = 0
								let studentCount = studentBillingMonth.studentBillingRows.count
								while studentNum < studentCount {
									if studentBillingMonth.studentBillingRows[studentNum].monthBilledSessions > 0 {
										billedMonthStudents += 1
									}
									studentNum += 1
								}

								yearSessionTotal += monthSessionTotal
								yearCostTotal += monthCostTotal
								yearRevenueTotal += monthRevenueTotal
								yearProfitTotal += monthProfitTotal
								
								totalSessionTotal += monthSessionTotal
								totalCostTotal += monthCostTotal
								totalRevenueTotal += monthRevenueTotal
								totalProfitTotal += monthProfitTotal
								
								// Determine profit changed compared to same month a year ago (starting after one year of tracking)
								financeSummaryRowNumber = financeSummaryArray.count
								if financeSummaryRowNumber > 11 {
									monthProfitChange = String( Int( round(monthProfitTotal / financeSummaryArray[financeSummaryRowNumber - 12].monthProfit * 100))) + "%"
								}
								// Add a new month to the array
								let newFinanceSummaryRow = FinanceSummaryRow(year: displayYearNum, month: monthArray[monthIndex], activeTutorsForMonth: activeMonthTutors, billedTutorsForMonth: billedMonthTutors, billedStudentsForMonth: billedMonthStudents, monthSessions: monthSessionTotal, monthCost: monthCostTotal, monthRevenue: monthRevenueTotal, monthProfit: monthProfitTotal, yearSessions: yearSessionTotal, yearCost: yearCostTotal, yearRevenue: yearRevenueTotal, yearProfit: yearProfitTotal, totalSessions: totalSessionTotal, totalCost: totalCostTotal, totalRevenue: totalRevenueTotal, totalProfit: totalProfitTotal, monthProfitChange: monthProfitChange)
								
								financeSummaryArray.append(newFinanceSummaryRow)
								
								billedMonthTutors = 0
								activeMonthTutors = 0
								billedMonthStudents = 0
								
								monthSessionTotal = 0
								monthCostTotal = 0.0
								monthRevenueTotal = 0.0
								monthProfitTotal = 0.0
								
								monthIndex += 1
								displayYearNum = " "
							}
						}
						
					}
					yearNum += 1
					displayYearNum = String(yearNum)
					monthIndex = 0
					
					yearSessionTotal = 0
					yearCostTotal = 0
					yearRevenueTotal = 0
					yearProfitTotal = 0
					
				}
			} catch {
				financeMessage = "ERROR: could not get FileID of Billed Tutor file: \(tutorBillingFileName)"
				print(financeMessage)
				await AppLogger.shared.log(financeMessage, level: .error)
			}
		}
		return(financeSummaryArray)
		
	}
}

