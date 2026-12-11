//
//  BillingArray.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-10-24.
//
import Foundation

// BillArray has the functions and data to process a set of Timesheets and store them in a format suitable for generating an invoice from.
// A BillArray has one BillClient for each client assigned to the Tutors being billed in this invoice.
// Each BillClient has one or more BillItems, which are the Timesheet rows (tutoring sessions) from the Timesheets for the Tutors being billed

class BillArray {
    
	var billClients = [BillClient]()			// Array of BillClients (one for each client in the invoice)
	var monthName: String					// Name of the month the invoice is for
	
	init(monthName: String) {
		self.monthName = monthName
	}
	
	// Adds a new client to a BillArray
	func addBillClient(newBillClient: BillClient) {
		self.billClients.append(newBillClient)
	}
	
	// Extract the data from a single Tutor Timesheet into arrays of BillItems under each applicable BillClient, each BillItem represents a single tutoring session.
	// The BillArray contains one BillClient for each month's Clients and each tutoring session for that Client is represented by a BillItem under that BillClient
	//
	@MainActor func processTimesheet(timesheet: Timesheet, billingMessages: WindowMessages, referenceData: ReferenceData) {
		var invoiceServiceName:String = "Not Found"
		var address1:String = " "
		var address2:String = " "
		var city:String = " "
		var state:String = " "
		var zipCode:String = " "
		var notes: String = ""
		var timesheetRowNum = 0
		while timesheetRowNum < timesheet.timesheetRows.count {
			let timesheetClientName = timesheet.timesheetRows[timesheetRowNum].clientName
			
			// If this is the first session processed for a client that month, create a new BillClient in the BillArray
			var (foundFlag, billClientNum) = findBillClientByName(billClientName: timesheetClientName)
			if !foundFlag {
				let studentName = timesheet.timesheetRows[timesheetRowNum].studentName
				let (studentFound, studentNum) = referenceData.students.findStudentByName(studentName: studentName)
				if studentFound, let studentNum {
					address1 = referenceData.students.studentsList[studentNum].studentContactAddress1
					address2 = referenceData.students.studentsList[studentNum].studentContactAddress2
					city = referenceData.students.studentsList[studentNum].studentContactCity
					state = referenceData.students.studentsList[studentNum].studentContactState
					zipCode = referenceData.students.studentsList[studentNum].studentContactZipCode
				} else {
					address1 = "Address not found"
					address2 = "address not found"
					city = " "
					state = " "
					zipCode = " "
				}
				let newBillClient = BillClient(clientName: timesheetClientName, clientEmail: timesheet.timesheetRows[timesheetRowNum].clientEmail, clientPhone: timesheet.timesheetRows[timesheetRowNum].clientPhone, clientAddress1: address1, clientAddress2: address2, clientCity: city, clientState: state, clientZipCode: zipCode)
				self.addBillClient(newBillClient: newBillClient)
				(foundFlag, billClientNum) = findBillClientByName(billClientName: timesheetClientName)
			}
			// Pull the data from the Timesheet row for a session
			let studentName = timesheet.timesheetRows[timesheetRowNum].studentName
			let serviceDate = timesheet.timesheetRows[timesheetRowNum].serviceDate
			let duration = timesheet.timesheetRows[timesheetRowNum].duration
			let timesheetServiceName = timesheet.timesheetRows[timesheetRowNum].timesheetServiceName
			let (serviceFound, serviceNum) = referenceData.services.findServiceByName(timesheetName: timesheetServiceName)
			if serviceFound, let serviceNum {
				invoiceServiceName = referenceData.services.servicesList[serviceNum].serviceInvoiceName
			} else {
				Task {
					let logMessage = "ERROR: Service: \(timesheetServiceName) not found processing timesheet"
					await AppLogger.shared.log(logMessage, level: .error)
				}
			}
			
			if timesheet.timesheetRows[timesheetRowNum].notes != "-" {
				notes = timesheet.timesheetRows[timesheetRowNum].notes
			}
				
			let tutorName = timesheet.timesheetRows[timesheetRowNum].tutorName
			let cost = timesheet.timesheetRows[timesheetRowNum].cost
			//Create new BillItem instance and add it to the BillClients array
			let newBillItem = BillItem(studentName: studentName, serviceDate: serviceDate, duration: duration, timesheetServiceName: timesheetServiceName, invoiceServiceName: invoiceServiceName, notes: notes, cost: cost, tutorName: tutorName)
			self.billClients[billClientNum].billItems.append(newBillItem)
			timesheetRowNum += 1
		}
	}
        
	// Finds a client in a BillArray by client name
	func findBillClientByName(billClientName: String) -> (Bool, Int) {
		
		
		if let index = billClients.firstIndex(
			where: { $0.clientName == billClientName }
		) {
			return (true, index)
		}
		return (false, 0)
	}
    
	// generateInvoice create an Invoice instance from a BillArray and generates progress messages to display as it proceeds
	@MainActor func generateInvoice( referenceData: ReferenceData, billingMessages: WindowMessages) -> Invoice {
		var clientPhone: String = ""
		var dueDateStr: String = ""
		let brandingTheme = "Standard"
		let accountCode = referenceData.dataCounts.accountCode
		let fixedQuantity: String = "1.0"
		
		let newInvoice = Invoice()
		var timesheetServiceName: String = ""
		var duration: Int = 0
		
		let dateFormatter = DateFormatter()
		dateFormatter.locale = Locale(identifier: "en_US_POSIX")
		dateFormatter.dateFormat = "MM/dd/yyyy"
		let invoiceDate = dateFormatter.string(from: Date())
		
		Task {
			let logMessage = "INFO: Generating invoice on \(invoiceDate)"
			print(logMessage)
			await AppLogger.shared.log(logMessage, newLine: true)
		}
		
		// Calculate the due date of the invoice, which is 7 days from today's date
		let calendar = Calendar.current
		let now = Date()
		let dueDate = calendar.date(byAdding: .day, value: 7, to: now)
		if let dueDate = dueDate {
			dueDateStr = dateFormatter.string(from: dueDate)
		} else {
			dueDateStr = invoiceDate
		}
		
		var clientNum = 0
		// Loop through each client in the billClients, which is a list of clients being billed in this invoice
		while clientNum < billClients.count {
			
			var billItemNum = 0
			// Loop through each tutoring session for the client
			while billItemNum < billClients[clientNum].billItems.count {
				
				// Use the Tutor Name from the BillArray to get the tutorNum from the Tutors referenceData
				let tutorName = billClients[clientNum].billItems[billItemNum].tutorName
				let (tutorFound, tutorNum) = referenceData.tutors.findTutorByName(tutorName: tutorName)
				if !tutorFound {
					let logMessage = "ERROR: could not find Tutor: \(tutorName) in ReferenceData parsing Bill Array for Client \(billClients[clientNum].clientName)"
					billingMessages.addMessageLine(windowLineText: WindowMessageLine(windowLineText: logMessage))
					Task {
						await AppLogger.shared.log(logMessage, level: .error)
					}
				} else if let tutorNum {
					
					// Take the timesheetServiceName and use it to find the tutorServiceNum of the Services assigned to the Tutor
					timesheetServiceName = billClients[clientNum].billItems[billItemNum].timesheetServiceName
					let (tutorServiceFound, tutorServiceNum) = referenceData.tutors.tutorsList[tutorNum].findTutorServiceByName(serviceName: timesheetServiceName)
					if !tutorServiceFound {
						let logMessage = "ERROR: could not find Timesheet Service: \(timesheetServiceName) assigned to Tutor: \(tutorName) parsing Bill Array for Client \(billClients[clientNum].clientName)"
						billingMessages.addMessageLine(windowLineText: WindowMessageLine(windowLineText: logMessage))
						Task {
							await AppLogger.shared.log(logMessage, level: .error)
						}
					} else if let tutorServiceNum {
						
						// Get the ServiceCode for the Service using the TimesheetServiceName
						let (serviceFound, serviceNum) = referenceData.services.findServiceByName(timesheetName: timesheetServiceName)
						if !serviceFound {
							let logMessage = "ERROR: could not find Service: \(timesheetServiceName) to get Service Code"
							billingMessages.addMessageLine(windowLineText: WindowMessageLine(windowLineText: logMessage))
							Task {
								await AppLogger.shared.log(logMessage, level: .error)
							}
						} else if let serviceNum {
							let serviceCode = referenceData.services.servicesList[serviceNum].serviceCode
							duration = billClients[clientNum].billItems[billItemNum].duration
							// Calculate costs for that Service for that Tutor
							let (quantity, rate, cost, price) = referenceData.tutors.tutorsList[tutorNum].tutorServices[tutorServiceNum].computeSessionCostPrice(duration: duration)
							
							// Get the Invoice Service Name and remove any commas from the name (there should not be any commas but this is a double check)
							let invoiceServiceName = referenceData.tutors.tutorsList[tutorNum].tutorServices[tutorServiceNum].invoiceServiceName.replacingOccurrences(of: ",", with: "")
							
							newInvoice.totalRevenue += price	// Increment the running total Revenue for this invoice
							newInvoice.totalCost += cost		// Increment the running total Cost for this invoice
							newInvoice.totalSessions += 1		// Increment the running total sessions for this invoice
							
							let studentName = billClients[clientNum].billItems[billItemNum].studentName
							let timesheetServiceName = billClients[clientNum].billItems[billItemNum].timesheetServiceName
							
							let (foundFlag, studentNum) = referenceData.students.findStudentByName(studentName: studentName)
							if !foundFlag {
								let logMessage = "ERROR: Could not find Student: \(studentName) in Students List"
								Task {
									await AppLogger.shared.log(logMessage, level: .error)
								}
								print(logMessage)
								billingMessages.addMessageLine(windowLineText: WindowMessageLine(windowLineText: logMessage))
							} else if let studentNum {
								let studentLocation = referenceData.students.studentsList[studentNum].studentLocation
								
								// Add a line to the invoice with the tutoring session data
								let invoiceLine = makeInvoiceLine(client: billClients[clientNum], item: billClients[clientNum].billItems[billItemNum], invoiceNum: referenceData.dataCounts.highestInvoiceNumber + 1, invoiceServiceName: invoiceServiceName, serviceCode: serviceCode, studentLocation: studentLocation, quantity: fixedQuantity, rate: rate, price: price, cost: cost, invoiceDate: invoiceDate, dueDate: dueDateStr, accountCode: accountCode, brandingTheme: brandingTheme)
								newInvoice.addInvoiceLine(invoiceLine: invoiceLine)
							}
						}
					}
				}
				billItemNum += 1
			}
			clientNum += 1
			referenceData.dataCounts.increaseHighestInvoiceNumber()				// Invoice numbers increase for each client (not each session)
		}

		newInvoice.totalProfit = newInvoice.totalRevenue - newInvoice.totalCost
		newInvoice.isInvoiceLoaded = true
		return(newInvoice)
	}
	
	// makeInvoiceLine builds the InvoiceLine for one tutoring session (BillItem) of a client
	//	Parameters:
	//		client: the BillClient being billed (supplies the name, email and address)
	//		item: the BillItem for the tutoring session
	//		invoiceNum: the invoice number for this client
	//		invoiceServiceName: the Service name to show on the invoice (commas already removed)
	//		serviceCode: the accounting code for the Service
	//		studentLocation: the Student's location (city)
	//		quantity, rate, price, cost: the amounts computed for the session
	//		invoiceDate, dueDate: the dates of the invoice, formatted as MM/dd/yyyy
	//		accountCode, brandingTheme: invoice-wide settings
	//	Returns:
	//		the InvoiceLine for the session
	//
	private func makeInvoiceLine(client: BillClient, item: BillItem, invoiceNum: Int, invoiceServiceName: String, serviceCode: String, studentLocation: String, quantity: String, rate: Double, price: Double, cost: Double, invoiceDate: String, dueDate: String, accountCode: String, brandingTheme: String) -> InvoiceLine {
		
		var description = item.serviceDate + " - " + invoiceServiceName + " - " + item.tutorName
		if item.notes != "" {
			description += " - " + item.notes
		}
		
		let taxCode = String(price.formatted(.number.grouping(.never).precision(.fractionLength(2)))) + PgmConstants.taxCodeString
		
		return InvoiceLine(invoiceNum: String(invoiceNum), clientName: client.clientName, clientEmail: client.clientEmail, addressLine1: client.clientAddress1, addressLine2: client.clientAddress2, city: client.clientCity, State: client.clientState, zipCode: client.clientZipCode, invoiceDate: invoiceDate, dueDate: dueDate, terms: PgmConstants.termsString, locationName: studentLocation, tutorName: item.tutorName, serviceCode: serviceCode, itemName: invoiceServiceName, description: description, quantity: quantity, duration: item.duration, rate: String(rate), amount: price, taxCode: taxCode, serviceDate: item.serviceDate, studentName: item.studentName, cost: cost, accountCode: accountCode, brandingTheme: brandingTheme)
	}
	
	// Prints a the elements of a BillArray (used for debugging processes)
	func printBillArray() {
		
		var clientNum = 0
		while clientNum < billClients.count {
			print("Client : \(billClients[clientNum].clientName) ")
			var billItemNum = 0
			while billItemNum < billClients[clientNum].billItems.count {
				print("     Bill Item: \(billClients[clientNum].billItems[billItemNum].studentName) \(billClients[clientNum].billItems[billItemNum].serviceDate) \(billClients[clientNum].billItems[billItemNum].timesheetServiceName) \(billClients[clientNum].billItems[billItemNum].duration) ")
				billItemNum += 1
			}
			clientNum += 1
		}
	}
            
}

