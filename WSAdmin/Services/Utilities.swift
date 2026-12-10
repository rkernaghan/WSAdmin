//
//  Utilities.swift
//  WSAdmin
//
//  Created by Russell Kernaghan on 2024-10-13.
//

import Foundation
import GoogleSignIn

// getFileID - gets the Google FileID of a file on Google Drive
//	Parameters:
//		fileName - name of the File to retrive Google File ID
//	Returns:
//		a boolean flag as to whether the FileID could be returned
//		a string containing the Google FileID
//
func getFileID(fileName: String) async throws -> (Bool, String) {
//	var fileID: String = ""
//	var fileFound: Bool = false
	var logMessage: String
		
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {
			// URL for Google Sheets API (escape backslashes and single quotes in the file name, as quotes delimit the name in the query)
			let escapedFileName = fileName.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
			let urlString = "https://www.googleapis.com/drive/v3/files?q=name='\(escapedFileName)' and trashed=false&fields=files(id,name)"
			guard let url = URL(string: urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "") else {
				logMessage = "ERROR: Invalid URL in GelFileID \(urlString)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
				return(false, " ")
			}
			
			// Set up the request with OAuth 2.0 token
			var request = URLRequest(url: url)
			request.httpMethod = "GET"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			
			// Fetch the data, retrying on transient errors
			let (data, _) = try await performRequestWithRetry(
				request: request,
				maxAttempts: PgmConstants.maxSheetAttempts,
				context: "Utilities.getFileID - Filename \(fileName)"
			)
			
			// Parse the JSON response
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
			   let files = json["files"] as? [[String: Any]], !files.isEmpty,
			   let fileID = files.first?["id"] as? String {
				return (true, fileID)
			} else {
				return (false, "")
			}
		}
		return (false, "")
	}
	else {
		return(false, "")
	}
}

// readSheetCells - reads a specific range of cells from a Google Sheet
//	Parameters:
//		fileID: the Google Drive FileID of the spreadsheet
//		range: the specific cell range to retrieve
//	Returns:
//		sheetData: an optional SheetData struct containing the retrieved cells in sheetdata.values
//	Throws:
//
func readSheetCells(fileID: String, range: String, logNote: String, trackVersion: Bool) async throws -> SheetData? {
	var sheetData: SheetData?
	var logMessage: String
	
	guard let accessToken = await TokenStore.shared.validAccessToken() else {
		return nil
	}
	
	// URL for Google Sheets API
	let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(fileID)/values/\(range)"
	guard let url = URL(string: urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "") else {
		logMessage = "ERROR: Bad URL in readSheetCells URL: \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw URLError(.badURL)
	}
	
	// Set up the request with OAuth 2.0 token
	var request = URLRequest(url: url)
	request.httpMethod = "GET"
	request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
	
	logMessage = "                     INFO: readSheetCells \(logNote) - Range: \(range), FileID \(fileID)"
	await AppLogger.shared.log(logMessage)
	
	// Perform the network request, retrying on transient errors and
	// 429/500/502/503/504 responses; throws on a final non-200 status.
	let (data, _) = try await performRequestWithRetry(
		request: request,
		maxAttempts: PgmConstants.maxReadAttempts,
		context: "Utilities.readSheetCells - Range: \(range), FileID: \(fileID)"
	)
	
	// Decode the JSON data into the SheetData structure
	do {
		sheetData = try JSONDecoder().decode(SheetData.self, from: data)
	} catch {
		logMessage = "ERROR: readSheetCells \(logNote) - Range: \(range), FileID \(fileID) - Decoding error: \(error)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw error
	}

	// Optimistic locking: remember what was loaded so writeSheetCells can detect outside changes
	if trackVersion, let sheetData {
		await SheetVersionStore.shared.recordSnapshot(fileID: fileID, range: range, values: sheetData.values, label: logNote)
	}

	return sheetData
}

extension SheetData {
	// SheetData defines its own init(from:), which removes the automatic memberwise initializer, so provide one here
	init(range: String, majorDimension: String, values: [[String]]) {
		self.range = range
		self.majorDimension = majorDimension
		self.values = values
	}
}

// readSheetRange - reads an unbounded range of cells from a Google Sheet to the first blank row
//	Parameters:
//		fileID: the Google Drive FileID of the spreadsheet
//		range: the column range and starting row to retrieve (e.g. "Sheet1!D2:F")
//		logNote: text identifying the caller, included in the log messages
//	Returns:
//		sheetData: an optional SheetData struct containing the retrieved cells in sheetdata.values, up to but not including the first blank row.
//		           sheetData.range is adjusted to the rows returned (e.g. "Sheet1!D2:F11" if row 12 is the first blank row).
//		           Returns nil if no valid access token is available.
//	Throws:
//
func readSheetRange(fileID: String, range: String, logNote: String) async throws -> SheetData? {

	// Read the whole open-ended range. The Sheets API returns rows down to the last row that has data, so a blank row in the
	// middle comes back as an empty (or all-empty) array, and blank rows after the last data row are not returned at all.
	// trackVersion is false because the snapshot would hold the untrimmed range rather than the rows returned here.
	guard let fullData = try await readSheetCells(fileID: fileID, range: range, logNote: logNote, trackVersion: false) else {
		return nil
	}

	// Keep rows up to, but not including, the first blank row. A row is blank when all of its cells are empty or whitespace.
	var rowsBeforeBlank = [[String]]()
	for row in fullData.values {
		let rowIsBlank = row.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
		if rowIsBlank {
			break
		}
		rowsBeforeBlank.append(row)
	}

	// Rebuild the range to cover only the rows kept, e.g. "Sheet1!D2:F" with a first blank row of 12 becomes "Sheet1!D2:F11".
	// If the range isn't in the expected "[Sheet!]<col><row>:<col>" form, fall back to the range the API reported.
	var returnedRange = fullData.range
	if let match = range.wholeMatch(of: /(.*!)?([A-Za-z]+)(\d+):([A-Za-z]+)/),
	   let startRow = Int(match.3) {
		let sheetPrefix = match.1.map(String.init) ?? ""
		let endRow = rowsBeforeBlank.isEmpty ? startRow : startRow + rowsBeforeBlank.count - 1		// nothing before the blank row reports the first row only
		returnedRange = "\(sheetPrefix)\(match.2)\(startRow):\(match.4)\(endRow)"
	}

	let logMessage = "                     INFO: readSheetRange \(logNote) - Range: \(range), FileID \(fileID) - \(rowsBeforeBlank.count) rows before first blank row"
	await AppLogger.shared.log(logMessage)

	return SheetData(range: returnedRange, majorDimension: fullData.majorDimension, values: rowsBeforeBlank)
}

// writeSheetCells - writes a set of cells to a Google Sheets spreadsheet
//	Parameters:
//		fileID: the Google Drive FileID of the spreadsheet to write to
//		range: the spreadsheet range to write to
//		values: a 2 dimensional array in row/column format of cells values to be written
//	Returns:
//		a boolean indicating whether the write operation was successful
//	Throws:
//
func writeSheetCells(fileID: String, range: String, values: [[String]], logNote: String) async throws -> Bool {
	var completionFlag: Bool = true
	var logMessage: String
	
	guard let accessToken = await TokenStore.shared.validAccessToken() else {
		return false
	}
	
	let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(fileID)/values/\(range)?valueInputOption=USER_ENTERED&includeValuesInResponse=true"
	guard let url = URL(string: urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "") else {
		logMessage = "ERROR: Invalid URL for Google Sheets API \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw URLError(.badURL)
	}
	
	// Prepare the request
	var request = URLRequest(url: url)
	request.httpMethod = "PUT"  // Using PUT to update the values in the sheet
	request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
	request.addValue("application/json", forHTTPHeaderField: "Content-Type")
	
	// Prepare the request body with the data to write
	let body: [String: Any] = [
		"range": range,
		"majorDimension": "ROWS",  // Writing row by row
		"values": values            // The 2D array of values to write
	]
	
	request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
	
	logMessage = "                    INFO: writeSheetCells - \(logNote), Range: \(range), FileID \(fileID)"
	await AppLogger.shared.log(logMessage, level: .info)

	// Optimistic locking: throws SheetError if the cells that were loaded have changed since.
	// Ranges that were not read with trackVersion: true (untracked) pass through.
	try await SheetVersionStore.shared.assertUnchanged(fileID: fileID, range: range)

	// Perform the network request, retrying on transient errors and
	// 429/500/502/503/504 responses; throws on a final non-200 status.
	let (data, _) = try await performRequestWithRetry(
		request: request,
		maxAttempts: PgmConstants.maxWriteAttempts,
		context: "Utilities.writeSheetCells - Range: \(range), FileID: \(fileID)"
	)

	// Replace the lock snapshot with what Google reports it wrote (no-op for untracked ranges)
	await SheetVersionStore.shared.recordWrite(fileID: fileID, range: range, responseData: data)

	return completionFlag
}

// requestAdditionalScopes - calls Google Cloud API to request user permission for additional API scope to read/write spreadsheet cells and get Google Drive FileID
//	Parameters:
//		additionalScopes: an array containing the Google Cloud Scopes requested
//	Returns:
//		a boolean indicating whether the request was successful
//
func requestAdditionalScopes(additionalScopes: [String]) async -> Bool {
	var requestResult: Bool = true
	var logMessage: String
	
	// The additional scopes you want to request
	logMessage = "INFO: Additional Scopes Requested: \(additionalScopes)"
	print(logMessage)
	await AppLogger.shared.log(logMessage)
	
	
	// Ensure the user is already signed in
	guard let currentUser = GIDSignIn.sharedInstance.currentUser else {
		logMessage = "INFO: User is not signed in"
		print(logMessage)
		await AppLogger.shared.log(logMessage)
		return(false)
	}
	
	do {
		// Use async/await to request additional scopes
		guard let presentingWindow = await NSApplication.shared.mainWindow else {
			return(false)
		}
		let _ = try await currentUser.addScopes(additionalScopes, presenting: presentingWindow)
		logMessage = "INFO: Additional scopes granted."
		print(logMessage)
		await AppLogger.shared.log(logMessage)
		
		// Access granted scopes if needed
		if let grantedScopes = currentUser.grantedScopes {
			logMessage = "INFO: Granted scopes: \(grantedScopes)"
			print(logMessage)
			await AppLogger.shared.log(logMessage)
		}
	} catch {
		// Handle errors
		logMessage = "ERROR:  Error requesting additional scopes: \(error.localizedDescription)"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
		requestResult = false
	}
	return(requestResult)
}

// renameGoogleDriveFile - renames a Google Drive File.  Used when a Tutor name changes to rename the Tutor's Timesheet or if resetting Test files and can't delete a file owned by someone else
//	Parameters:
//		fileID: the Google Drive FileID of the file being renamed
//		newName: the name the file should be renamed to
//	Returns:
//		a boolean indicating whether the rename was successful
//
func renameGoogleDriveFile(fileID: String, newName: String) async throws -> Bool {
	var renameResult: Bool = true
	let urlString = "https://www.googleapis.com/drive/v3/files/\(fileID)"
	var logMessage: String
	    
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {
			guard let url = URL(string: urlString) else {
				logMessage = "ERROR: invalid URLString in renameGoogleDrive URL: \(urlString)"
				await AppLogger.shared.log(logMessage, level: .error)
				throw URLError(.badURL)
			}
			
			// Set up the request
			var request = URLRequest(url: url)
			request.httpMethod = "PATCH"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			// Request body with the new name
			let body: [String: Any] = [
				"name": newName
			]
			request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
			
			// Perform the network request using async/await
			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.renameGoogleDriveFile - for New Filename \(newName)"
			)
			
			// Handle the response
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
				logMessage = "INFO: Google Drive File renamed to: \(newName) successfully: \(json)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .info)
			}
		} else {
			renameResult = false
		}
	} else {
		renameResult = false
	}
	return(renameResult)
}

// copyGoogleDriveFile - copies a Google Drive file into a new file.  Used to create new Timesheets for new Tutors; and new Timesheets and Tutor/Student billing summary files for a new calendar year
//	Parameters:
//		sourceFileID: Google Drive FileID of the Google Drive file being copied
//		newFileName: name of the Google Drive file to create and copy into
//		parentFolderID: optional Google Drive FileID of the folder to create the new file in (if nil, Drive places it in the same folder as the source file)
//	Returns:
//		Success/Fail flag for copy operation
//		Optional FileID if copy successful
//
func copyGoogleDriveFile(sourceFileId: String, newFileName: String, parentFolderID: String? = nil) async throws -> (Bool, String?) {
	var logMessage: String
	
	let urlString = "https://www.googleapis.com/drive/v3/files/\(sourceFileId)/copy"
	
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {
			guard let url = URL(string: urlString) else {
				logMessage = "ERROR: Utilities.copyGoogleDriveFile - bad URL for source file \(sourceFileId)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
				return (false, nil)
			}
			
			// Set up the request
			var request = URLRequest(url: url)
			request.httpMethod = "POST"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			// Request body with the new file name (and destination folder, if one was specified)
			var body: [String: Any] = [
				"name": newFileName
			]
			if let parentFolderID {
				body["parents"] = [parentFolderID]
			}
			request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
			
			// Perform the network request asynchronously
			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.copyGoogleDriveFile - for New Filename \(newFileName)"
			)
			
			// Parse the response JSON and pull out the new file's ID
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
			   let newFileId = json["id"] as? String {
				logMessage = "INFO: Google Drive File \(newFileName) copied successfully"
				print(logMessage)
				await AppLogger.shared.log(logMessage)
				return (true, newFileId)
			} else {
				logMessage = "ERROR: Utilities.copyGoogleDriveFile - copy succeeded but response had no file id for New Filename \(newFileName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
				return (false, nil)
			}
		}
	}
	return (false, nil)
}

// getFolderID - gets the Google FileID of a folder on Google Drive
//	Parameters:
//		folderName: name of the Google Drive folder to find
//		parentFolderID: optional Google Drive FileID of the folder to search in (used to find a subfolder); if nil, searches all of Drive
//	Returns:
//		a boolean flag as to whether the folder was found
//		a string containing the folder's Google FileID (empty if not found)
//
func getFolderID(folderName: String, parentFolderID: String? = nil) async throws -> (Bool, String) {
	var logMessage: String

	guard let accessToken = await TokenStore.shared.validAccessToken() else {
		logMessage = "ERROR: Utilities.getFolderID - no Access Token looking up folder \(folderName)"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
		return (false, "")
	}

	let escapedName = folderName.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
	var query = "mimeType='application/vnd.google-apps.folder' and name='\(escapedName)' and trashed=false"
	if let parentFolderID {
		query += " and '\(parentFolderID)' in parents"
	}

	var components = URLComponents(string: "https://www.googleapis.com/drive/v3/files")
	components?.queryItems = [
		URLQueryItem(name: "q", value: query),
		URLQueryItem(name: "fields", value: "files(id,name)")
	]
	guard let url = components?.url else {
		logMessage = "ERROR: Utilities.getFolderID - invalid URL looking up folder \(folderName)"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
		return (false, "")
	}

	var request = URLRequest(url: url)
	request.httpMethod = "GET"
	request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

	let (data, _) = try await performRequestWithRetry(
		request: request,
		maxAttempts: PgmConstants.maxSheetAttempts,
		context: "Utilities.getFolderID - for Folder \(folderName)"
	)

	guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
	      let folders = json["files"] as? [[String: Any]],
	      let firstFolder = folders.first,
	      let folderID = firstFolder["id"] as? String else {
		return (false, "")
	}

	if folders.count > 1 {
		logMessage = "WARNING: Utilities.getFolderID - \(folders.count) folders named \(folderName) found, using the first one"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .warning)
	}
	return (true, folderID)
}

// createFolder - creates a new folder on Google Drive
//	Parameters:
//		folderName: name of the Google Drive folder to create
//		parentFolderID: optional Google Drive FileID of the folder to create it in (used to create a subfolder); if nil, creates it in the top level of My Drive
//	Returns:
//		a boolean flag as to whether the folder was created
//		a string containing the new folder's Google FileID (empty if not created)
//
func createFolder(folderName: String, parentFolderID: String? = nil) async throws -> (Bool, String) {
	var logMessage: String

	guard let accessToken = await TokenStore.shared.validAccessToken() else {
		logMessage = "ERROR: Utilities.createFolder - no Access Token creating folder \(folderName)"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
		return (false, "")
	}

	guard let url = URL(string: "https://www.googleapis.com/drive/v3/files") else {
		logMessage = "ERROR: Utilities.createFolder - invalid URL creating folder \(folderName)"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
		return (false, "")
	}

	var body: [String: Any] = [
		"name": folderName,
		"mimeType": "application/vnd.google-apps.folder"
	]
	if let parentFolderID {
		body["parents"] = [parentFolderID]
	}

	var request = URLRequest(url: url)
	request.httpMethod = "POST"
	request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
	request.addValue("application/json", forHTTPHeaderField: "Content-Type")
	request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])

	let (data, _) = try await performRequestWithRetry(
		request: request,
		maxAttempts: PgmConstants.maxSheetAttempts,
		context: "Utilities.createFolder - for Folder \(folderName)"
	)

	guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
	      let folderID = json["id"] as? String else {
		logMessage = "ERROR: Utilities.createFolder - create succeeded but response had no folder id for Folder \(folderName)"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
		return (false, "")
	}

	logMessage = "INFO: Created Google Drive folder: \(folderName)"
	print(logMessage)
	await AppLogger.shared.log(logMessage, level: .info)
	return (true, folderID)
}

// getOrCreateFolderID - gets the Google FileID of a folder on Google Drive, creating the folder if it doesn't exist
//	Parameters:
//		folderName: name of the Google Drive folder to find or create
//		parentFolderID: optional Google Drive FileID of the folder to search/create in (used for a subfolder)
//	Returns:
//		a boolean flag as to whether the folder was found or created
//		a string containing the folder's Google FileID (empty if neither)
//
func getOrCreateFolderID(folderName: String, parentFolderID: String? = nil) async throws -> (Bool, String) {
	let (folderFound, folderID) = try await getFolderID(folderName: folderName, parentFolderID: parentFolderID)
	if folderFound {
		return (true, folderID)
	}
	return try await createFolder(folderName: folderName, parentFolderID: parentFolderID)
}

// addPermissionToFile - Function to add a permission to a Google Drive file
//	Parameters:
//		fileID: the Google Drive FileID of the file
//		role: file access permission being granted to user (e.g. "reader" or "writer")
//		type: role type (e.g. "user", "group", "domain", "anyone"
//		emailAddress: email address of user being given permission to the file
//	Returns:
//		returns a response JSON
//	Throws:
//
func addPermissionToFile(fileID: String, role: String, type: String, emailAddress: String? = nil, sendNotificationEmail: Bool) async throws -> [String: Any]? {
	var logMessage: String
	
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {
			
			let urlString = "https://www.googleapis.com/drive/v3/files/\(fileID)/permissions?sendNotificationEmail=\(sendNotificationEmail)"
			
			guard let url = URL(string: urlString) else {
				logMessage = "ERROR: invalid URLString in addPermissionToFile URL: \(urlString)"
				await AppLogger.shared.log(logMessage, level: .error)
				throw URLError(.badURL)
			}
			
			// Set up the request
			var request = URLRequest(url: url)
			request.httpMethod = "POST"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			// Request body for the permission
			var body: [String: Any] = [
				"role": role,   // e.g., "reader" or "writer"
				"type": type    // e.g., "user", "group", "domain", "anyone"
			]
			if let email = emailAddress, type == "user" || type == "group" {
				body["emailAddress"] = email
			}
			
			request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])

			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.addPermissionToFile - URLSession request failed for File ID: \(fileID), email: \(String(describing: emailAddress)), request URL: \(request)"
			)
			
			// Parse and return the response JSON
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
				logMessage = "INFO: Permission: \(role) added successfully for \(emailAddress)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .info)
				return json
			}
		}
	}
	return nil
}


// getSheetIdsByName - Function to get the sheet IDs of all of the sheets in a Google Drive spreadsheet with a single API call.
// Use this instead of calling getSheetIdByName repeatedly (once per sheet) when several sheets in the same spreadsheet are needed.
//	Parameters:
//		spreadsheetID: the Google Drive FileID of the spreadsheet
//	Returns:
//		a dictionary of sheet name to sheet ID for every sheet in the spreadsheet (empty if the response could not be parsed),
//		or nil if no valid access token is available.  The count of the dictionary is the count of sheets in the spreadsheet.
//	Throws:
//
func getSheetIdsByName(spreadsheetID: String) async throws -> [String: Int]? {
	var logMessage: String
	
	let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(spreadsheetID)?fields=sheets.properties(sheetId,title)"
	
	guard let accessToken = await TokenStore.shared.validAccessToken() else {
		return nil
	}
	
	guard let url = URL(string: urlString) else {
		logMessage = "ERROR: invalid URLString in getSheetIdsByName URL: \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw URLError(.badURL)
	}
	
	// Set up the request
	var request = URLRequest(url: url)
	request.httpMethod = "GET"
	request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
	
	let (data, _) = try await performRequestWithRetry(
		request: request,
		maxAttempts: PgmConstants.maxSheetAttempts,
		context: "Utilities.getSheetIdsByName - SpreadsheetID: \(spreadsheetID)"
	)
	
	// Parse the response JSON into a sheet name to sheet ID dictionary
	var sheetIDs = [String: Int]()
	if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
	   let sheets = json["sheets"] as? [[String: Any]] {
		for sheet in sheets {
			if let properties = sheet["properties"] as? [String: Any],
			   let title = properties["title"] as? String,
			   let sheetId = properties["sheetId"] as? Int {
				sheetIDs[title] = sheetId
			}
		}
	}
	return sheetIDs
}

// getSheetIDByName- Function to get the sheet ID of an individual sheet in a Google Drive spreadsheet
// This makes one API call per lookup; when looking up several sheets in one spreadsheet use getSheetIdsByName once instead.
//	Parameters:
//		spreadsheetID: the Google Drive FileID of the spreadsheet
//		sheetName: the name of individual sheet in the spreadsheet
//	Returns:
//		returns the sheet ID of the sheet in the Google Drive spreadsheet, or nil if the sheet was not found
//	Throws:
//
func getSheetIdByName(spreadsheetID: String, sheetName: String) async throws -> Int? {
	return try await getSheetIdsByName(spreadsheetID: spreadsheetID)?[sheetName]
}

// Function to add a new sheet to a Google Sheets spreadsheet
//	Parameters:
//		spreadsheetID: the Google Drive FileID of the spreadsheet
//		sheetTitle: the name of the new sheet being added to the spreadsheet
//	Returns:
//		returns the fileID of the new Google Drive spreadsheet sheet
//	Throws:
//
func createNewSheetInSpreadsheet(spreadsheetID: String, sheetTitle: String) async throws -> [String: Any]? {
	var logMessage: String
	
	let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(spreadsheetID):batchUpdate"
    
	guard let url = URL(string: urlString) else {
		logMessage = "ERROR: invalid URLString in createNewSheetInSpreadsheet URL: \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw URLError(.badURL)
	}
	
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {
			// Set up the request
			var request = URLRequest(url: url)
			request.httpMethod = "POST"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			// Request body for creating a new sheet
			let body: [String: Any] = [
				"requests": [
					[
						"addSheet": [
							"properties": [
								"title": sheetTitle
							]
						]
					]
				]
			]
			request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
			
			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.createNewSheetInSpreadsheet - Sheet Title \(sheetTitle), SpreadsheetID: \(spreadsheetID)"
			)
			
			// Parse and return the response JSON
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
				logMessage = "INFO: New Tutor Details Sheet: \(sheetTitle) created successfully"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .info)
				return json
			}
		}
	}
    
	return nil
}


// renameSheetInSpreadsheet = Function to rename a specific sheet in a Google Sheets spreadsheet
//	Parameters:
//		spreadsheetID: the Google Drive FileID of the spreadsheet
//		sheetID: the ID of the individual sheet in the spreadsheet to be renamed
//		newSheetName: the name to rename the sheet in the spreadsheet to
//	Returns:
//		returns a success/fail boolean
//	Throws:
//
func renameSheetInSpreadsheet(spreadsheetID: String, sheetId: Int, newSheetName: String) async throws -> Bool {
	var renameResult: Bool = true
	var logMessage: String
	    
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {
			
			let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(spreadsheetID):batchUpdate"
			
			guard let url = URL(string: urlString) else {
				logMessage = "ERROR: invalid URLString in renameGSheetInSpreadsheet URL: \(urlString)"
				await AppLogger.shared.log(logMessage, level: .error)
				throw URLError(.badURL)
			}
			
			// Set up the request
			var request = URLRequest(url: url)
			request.httpMethod = "POST"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			// Request body with batchUpdate to rename the sheet
			let body: [String: Any] = [
				"requests": [
					[
						"updateSheetProperties": [
							"properties": [
								"sheetId": sheetId,
								"title": newSheetName
							],
							"fields": "title"
						]
					]
				]
			]
			
			request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
			
			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.renameSheetInSpreadsheet - New Filename \(newSheetName), SpreadsheetID: \(spreadsheetID)"
			)
			
			// Handle the response
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
				logMessage = "INFO: Sheet renamed successfully to \(newSheetName)"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .info)
			}
		} else {
			renameResult = false
		}
		
	} else {
		renameResult = false
	}
	
	return(renameResult)
}

// deleteSheet - Function to delete a sheet from a Google Sheets spreadsheet
//	Parameters:
//		spreadsheetID: the Google Drive FileID of the spreadsheet
//		sheetID: the ID of the individual sheet in the spreadsheet to be deleted
//		newSheetName: the name to rename the sheet in the spreadsheet to
//	Returns:
//		returns a response JSON
//	Throws:
//
func deleteSheet(spreadsheetID: String, sheetID: Int) async throws -> [String: Any]? {
	var logMessage: String
	let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(spreadsheetID):batchUpdate"
	
	guard let url = URL(string: urlString) else {
		logMessage = "ERROR: invalid URLString in deleteSheet URL: \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw URLError(.badURL)
	}
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {		// Set up the request
			var request = URLRequest(url: url)
			request.httpMethod = "POST"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			// Request body to delete a sheet
			let body: [String: Any] = [
				"requests": [
					[
						"deleteSheet": [
							"sheetId": sheetID
						]
					]
				]
			]
			request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
			
			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.deleteSheet - SpreadSheet ID \(spreadsheetID), Sheet Num \(sheetID)"
			)
			
			// Parse and return the response JSON
			if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
				logMessage = "INFO: Sheet deleted successfully"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .info)
				return json
			}
		}
	}
	return nil
}

// deleteFile - Function to permanently delete an entire file from Google Drive
//	Parameters:
//		fileID: the Google Drive FileID of the file to delete
//	Returns:
//		a boolean flag as to whether the file was deleted successfully
//	Throws:
//
func deleteFile(fileID: String) async throws -> Bool {
	var logMessage: String
	let urlString = "https://www.googleapis.com/drive/v3/files/\(fileID)"

	guard let url = URL(string: urlString) else {
		logMessage = "ERROR: invalid URLString in deleteFile URL: \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw URLError(.badURL)
	}
	guard let accessToken = await TokenStore.shared.validAccessToken() else {
		return false
	}

	var request = URLRequest(url: url)
	request.httpMethod = "DELETE"
	request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

	// Drive's DELETE endpoint returns 204 No Content on success, so accept 204 as well as 200
	_ = try await performRequestWithRetry(
		request: request,
		maxAttempts: PgmConstants.maxSheetAttempts,
		context: "Utilities.deleteFile - FileID \(fileID)",
		acceptedStatusCodes: [200, 204]
	)
	
	logMessage = "INFO: File deleted successfully - FileID: \(fileID)"
	print(logMessage)
	await AppLogger.shared.log(logMessage, level: .info)
	return true
}

struct GoogleSheetsResponse: Codable {
	struct Sheet: Codable {
		let properties: Properties
	}
	
	struct Properties: Codable {
		let title: String
		let sheetId: Int
	}
	
	let sheets: [Sheet]
}

// getSheetCount - Function to return the count of sheets in a Google Drive spreadsheet
//	Parameters:
//		spreadsheetID: the Google Drive FileID of the spreadsheet
//	Returns:
//		returns an integer count of sheets
//	Throws: 
//
func getSheetCount(spreadsheetID: String) async throws -> Int {
	var logMessage: String
	var sheetCount: Int = 0
	
	// Only request the sheet properties that GoogleSheetsResponse decodes, not the whole spreadsheet's metadata
	let urlString = "https://sheets.googleapis.com/v4/spreadsheets/\(spreadsheetID)?fields=sheets.properties(sheetId,title)"
	guard let url = URL(string: urlString) else {
		logMessage = "ERROR: invalid URLString in getSheetCount URL: \(urlString)"
		await AppLogger.shared.log(logMessage, level: .error)
		throw NSError(domain: "Invalid URL", code: -1, userInfo: nil)
	}
	let accessToken = await TokenStore.shared.validAccessToken()
	if accessToken != nil {
		if let accessToken = accessToken {

			var request = URLRequest(url: url)
			request.httpMethod = "GET"
			request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
			//		request.addValue("application/json", forHTTPHeaderField: "Content-Type")
			
			let maxAttempts = PgmConstants.maxSheetAttempts // number of times to retry
			
			let (data, response) = try await performRequestWithRetry(
				request: request,
				maxAttempts: maxAttempts,
				context: "Utilities.getSheetCount - SpreadSheet ID \(spreadsheetID)"
			)
			
			// Parse the JSON response
			let googleSheetsResponse = try JSONDecoder().decode(GoogleSheetsResponse.self, from: data)
			sheetCount = googleSheetsResponse.sheets.count
		}
	}
	// Return the count of sheets
	return sheetCount
		
}


// TokenStore - holds the signed-in user's Google OAuth tokens and hands out a valid access token, refreshing it
// when it is close to expiring.  It is an actor so the tokens can be read and refreshed safely from any task (as Swift 6
// requires), and so tasks that need a refresh at the same time share one refresh request instead of each sending one.
//
actor TokenStore {
	static let shared = TokenStore()
	
	private var accessToken: String?
	private var refreshToken: String?
	private var clientID: String?
	private var expiresAt: Date?
	
	private var refreshTask: Task<(accessToken: String, expiresAt: Date)?, Never>?	// The refresh in progress, if any
	private var lastFailedRefreshAt: Date?						// When the most recent refresh failed
	private var generation: Int = 0							// Changes on every set() or clear(), so a refresh that finishes after a sign-out or new sign-in is discarded
	
	private let refreshMargin: TimeInterval = 120					// Refresh the token when it has less than 2 minutes left
	private let failedRefreshCooldown: TimeInterval = 30				// After a failed refresh, wait 30 seconds before trying again
	
	// set - stores the tokens from a successful Google sign-in
	//	Parameters:
	//		accessToken: the OAuth access token
	//		refreshToken: the OAuth refresh token used to get a new access token when it expires
	//		clientID: the app's Google OAuth client ID
	//		expiresAt: when the access token expires
	//
	func set(accessToken: String, refreshToken: String, clientID: String?, expiresAt: Date) {
		self.accessToken = accessToken
		self.refreshToken = refreshToken
		self.clientID = clientID
		self.expiresAt = expiresAt
		generation += 1
		refreshTask = nil
		lastFailedRefreshAt = nil
	}
	
	// clear - removes all tokens when the user signs out
	//
	func clear() {
		accessToken = nil
		refreshToken = nil
		clientID = nil
		expiresAt = nil
		generation += 1
		refreshTask = nil
		lastFailedRefreshAt = nil
	}
	
	// validAccessToken - returns an access token that is valid for at least another 2 minutes, refreshing it if needed
	//	Returns:
	//		the access token, or nil if the user is not signed in or the token could not be refreshed
	//
	func validAccessToken() async -> String? {
		var logMessage: String
		
		guard let accessToken else {
			return nil								// Not signed in
		}
		
		if let expiresAt, expiresAt.timeIntervalSinceNow > refreshMargin {
			return accessToken
		}
		
		// Another task is already refreshing the token - wait for its result instead of sending a second request
		if let refreshTask {
			return await refreshTask.value?.accessToken
		}
		
		// A refresh failed recently - don't try again yet.  Without this, an ERROR logged by a failed refresh sends an
		// error alert, whose own refresh fails and logs another ERROR, in an endless loop
		if let lastFailedRefreshAt, Date().timeIntervalSince(lastFailedRefreshAt) < failedRefreshCooldown {
			return nil
		}
		
		guard let refreshToken, let clientID else {
			lastFailedRefreshAt = Date()
			logMessage = "ERROR: TokenStore - Refresh Token or Client ID is nil, can't refresh the Access Token"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			return nil
		}
		
		logMessage = "INFO: Access Token expiring, refreshing it"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .info)
		
		let startingGeneration = generation
		let task = Task { await TokenStore.requestNewAccessToken(refreshToken: refreshToken, clientID: clientID) }
		refreshTask = task
		let result = await task.value
		
		// If the user signed out or signed in again while the refresh was running, ignore its result
		guard generation == startingGeneration else {
			return self.accessToken
		}
		refreshTask = nil
		
		if let result {
			self.accessToken = result.accessToken
			self.expiresAt = result.expiresAt
			return result.accessToken
		}
		
		lastFailedRefreshAt = Date()
		logMessage = "WARNING: Could not refresh Access Token"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .warning)
		return nil
	}
	
	// requestNewAccessToken - asks Google for a new access token using the refresh token
	//	Parameters:
	//		refreshToken: the OAuth refresh token
	//		clientID: the app's Google OAuth client ID
	//	Returns:
	//		the new access token and when it expires, or nil if the request failed
	//
	private static func requestNewAccessToken(refreshToken: String, clientID: String) async -> (accessToken: String, expiresAt: Date)? {
		var logMessage: String
		
		guard let url = URL(string: "https://oauth2.googleapis.com/token") else {
			return nil
		}
		
		// Set up the request parameters
		var request = URLRequest(url: url)
		request.httpMethod = "POST"
		request.addValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
		
		// HTTP request body with URL-encoded parameters
		let bodyParameters = [
			"client_id": clientID,
			"refresh_token": refreshToken,
			"grant_type": "refresh_token"
		]
		request.httpBody = bodyParameters.map { "\($0.key)=\($0.value)" }.joined(separator: "&").data(using: .utf8)
		
		do {
			// performRequestWithRetry logs the failure itself if the request doesn't succeed
			let (data, _) = try await performRequestWithRetry(
				request: request,
				maxAttempts: PgmConstants.maxSheetAttempts,
				context: "TokenStore.requestNewAccessToken"
			)
			
			// Parse the response JSON to retrieve the new access token
			guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
			      let newAccessToken = json["access_token"] as? String,
			      let expiresIn = json["expires_in"] as? Double
			else {
				logMessage = "ERROR: Invalid JSON structure in response to Access Token refresh"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .error)
				return nil
			}
			return (newAccessToken, Date().addingTimeInterval(expiresIn))
		} catch {
			return nil
		}
	}
}



import Foundation

/// Performs a URLSession data task with automatic retry on transient network
/// errors and HTTP 429/500/502/503/504 responses. Honors the Retry-After
/// header for 429s (capped at `maxRetryAfterSeconds`), and falls back to
/// exponential backoff (1, 2, 4, 8... seconds) for everything else.
///
/// This centralizes the retry loop previously duplicated across
/// refreshAccessToken, getSheetCount, deleteSheet, renameSheetInSpreadsheet,
/// createNewSheetInSpreadsheet, and writeSheetCells.
///
/// - Parameters:
///   - request: the URLRequest to perform.
///   - maxAttempts: maximum number of attempts before giving up and throwing.
///   - context: a short string identifying the caller and relevant IDs, used
///     as the prefix for every log message this function writes — e.g.
///     `"writeSheetCells - Range: A1:B2, FileID abc123"`. Keep it specific
///     enough to find the right log lines, since this function's own log
///     lines no longer include per-call-site details beyond what you pass in.
///   - acceptedStatusCodes: the status codes treated as success. Defaults to
///     `[200]`; pass `[200, 204]` for endpoints such as Drive's DELETE that
///     return 204 No Content.
/// - Returns: the successful `(Data, HTTPURLResponse)` pair once the request
///   returns an accepted status code.
/// - Throws: the underlying `URLSession` error if attempts are exhausted on
///   a transport failure; an `NSError` (domain `"Invalid Response"`) if the
///   response isn't an `HTTPURLResponse`, or if the final status code isn't
///   an accepted one after retries are exhausted.
func performRequestWithRetry(
	request: URLRequest,
	maxAttempts: Int,
	context: String,
	acceptedStatusCodes: Set<Int> = [200]
) async throws -> (Data, HTTPURLResponse) {
	
	let retryableStatusCodes: Set<Int> = [429, 500, 502, 503, 504]
	let maxRetryAfterSeconds = 60
	
	var attempt = 0
	
	while true {
		attempt += 1
		
		let data: Data
		let response: URLResponse
		
		do {
			(data, response) = try await URLSession.shared.data(for: request)
		} catch {
			if attempt < maxAttempts {
				let delaySeconds = 1 << (attempt - 1) // 1, 2, 4, 8...
				let logMessage = "WARNING: \(context) - URLSession request failed: \(error.localizedDescription), retrying in \(delaySeconds) seconds (attempt \(attempt))"
				print(logMessage)
				await AppLogger.shared.log(logMessage, level: .warning)
				try await Task.sleep(nanoseconds: UInt64(delaySeconds) * 1_000_000_000)
				continue
			} else {
				let logMessage = "ERROR: \(context) - URLSession request failed after \(attempt) attempts: \(error.localizedDescription)"
				await AppLogger.shared.log(logMessage, level: .error)
				throw error
			}
		}
		
		guard let httpResponse = response as? HTTPURLResponse else {
			let logMessage = "ERROR: \(context) - response was not an HTTPURLResponse"
			await AppLogger.shared.log(logMessage, level: .error)
			throw NSError(domain: "Invalid Response", code: -1, userInfo: nil)
		}
		
		let statusCode = httpResponse.statusCode
		
		if retryableStatusCodes.contains(statusCode), attempt < maxAttempts {
			let delaySeconds: Int
			if statusCode == 429, let retryAfterSeconds = retryAfterDelay(from: httpResponse) {
				delaySeconds = min(retryAfterSeconds, maxRetryAfterSeconds)
			} else {
				delaySeconds = 1 << (attempt - 1) // 1, 2, 4, 8...
			}
			
			let logMessage = "WARNING: \(context) - HTTP \(statusCode), retrying in \(delaySeconds) seconds (attempt \(attempt))"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .warning)
			try await Task.sleep(nanoseconds: UInt64(delaySeconds) * 1_000_000_000)
			continue
		}
		
		// Single throw point for a final non-200 status, whether or not it
		// was ever retryable — no separate post-loop check needed.
		guard acceptedStatusCodes.contains(statusCode) else {
			let errorDetails = httpErrorDetails(from: data)
			let logMessage = "ERROR: \(context) - HTTP Result Error Code: \(statusCode), Response: \(errorDetails)"
			print(logMessage)
			await AppLogger.shared.log(logMessage, level: .error)
			throw NSError(domain: "Invalid Response", code: statusCode, userInfo: ["responseBody": errorDetails])
		}
		
		return (data, httpResponse)
	}
}

/// Builds a log-friendly description of the body of a failed HTTP response.
/// Google APIs return errors as JSON in the form
/// `{"error": {"code": 400, "message": "...", "status": "INVALID_ARGUMENT"}}`;
/// when the body has that shape, the status and message are pulled out and the
/// full JSON is appended. An HTML error page (which docs.google.com endpoints
/// return) is reduced to its title and visible text, without scripts, styles or
/// tags. Any other body is returned as text. Text is truncated to `maxLength` characters.
func httpErrorDetails(from data: Data, maxLength: Int = 1000) -> String {
	guard !data.isEmpty else {
		return "(empty body)"
	}

	let bodyText = String(decoding: data, as: UTF8.self)

	func truncated(_ text: String) -> String {
		text.count > maxLength ? String(text.prefix(maxLength)) + "... (truncated)" : text
	}

	if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
	   let error = json["error"] as? [String: Any] {
		let status = error["status"] as? String ?? "unknown status"
		let message = error["message"] as? String ?? "no message"
		return "\(status): \(message) | JSON: \(truncated(bodyText))"
	}

	if bodyText.range(of: "<html", options: .caseInsensitive) != nil {
		var title = ""
		if let titleMatch = bodyText.range(of: "(?is)<title[^>]*>(.*?)</title>", options: .regularExpression) {
			title = bodyText[titleMatch]
				.replacingOccurrences(of: "(?is)</?title[^>]*>", with: "", options: .regularExpression)
				.trimmingCharacters(in: .whitespacesAndNewlines)
		}
		let visibleText = bodyText
			.replacingOccurrences(of: "(?is)<(script|style|title)[^>]*>.*?</\\1>", with: " ", options: .regularExpression)
			.replacingOccurrences(of: "(?s)<[^>]+>", with: " ", options: .regularExpression)
			.replacingOccurrences(of: "&#39;", with: "'")
			.replacingOccurrences(of: "&quot;", with: "\"")
			.replacingOccurrences(of: "&amp;", with: "&")
			.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
			.trimmingCharacters(in: .whitespacesAndNewlines)
		return "HTML page - Title: \(title.isEmpty ? "(none)" : title) | Text: \(truncated(visibleText.isEmpty ? "(none)" : visibleText))"
	}

	return truncated(bodyText)
}

/// Parses the Retry-After header from an HTTP response, which per RFC 7231
/// can be either a delay in seconds ("120") or an HTTP-date
/// ("Wed, 21 Oct 2025 07:28:00 GMT"). Returns nil if the header is absent
/// or unparseable, so callers can fall back to their own backoff strategy.
/// Callers are responsible for capping the returned value.
func retryAfterDelay(from response: HTTPURLResponse) -> Int? {
	guard let value = response.value(forHTTPHeaderField: "Retry-After") else {
		return nil
	}
	
	// Most common case: a plain integer number of seconds
	if let seconds = Int(value) {
		return max(0, seconds)
	}
	
	// Less common: an HTTP-date giving the exact time to retry at
	let formatter = DateFormatter()
	formatter.locale = Locale(identifier: "en_US_POSIX")
	formatter.timeZone = TimeZone(identifier: "GMT")
	formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
	
	if let date = formatter.date(from: value) {
		let interval = date.timeIntervalSinceNow
		return interval > 0 ? Int(interval.rounded(.up)) : 0
	}
	
	return nil
}

func getCurrentMonthYear() -> (String, String) {
	    var currentMonthName: String = ""
	    var currentYearName: String = ""
	      
	    if let monthInt = Calendar.current.dateComponents([.month], from: Date()).month {
		    currentMonthName = monthArray[monthInt - 1]
	    }
	    
	    if let yearInt = Calendar.current.dateComponents([.year], from: Date()).year {
		    currentYearName = String(yearInt)
	    }
	    return(currentMonthName, currentYearName)
}

// getPrevMonthYear - Function to check if the user has a valid, non-expired OAuth Access Token and
//		if not attempt to refresh the Access Token
//	Parameters:
//		none
//	Returns:
//		returns strings containing the name of the previous month and the year of that month (in case previous month is December)
//	Throws:
//
func getPrevMonthYear() -> (String, String) {
	    var prevMonthName: String = ""
	    var billingYear: String = ""
	    
	    if let monthInt = Calendar.current.dateComponents([.month], from: Date()).month {
			var prevMonthInt = monthInt - 2                  // subtract 2 from current month name to get prev month with 0-based array index
			if prevMonthInt == -1 {
				prevMonthInt = 11
			}
			// Get previous month name
			prevMonthName = monthArray[prevMonthInt]
	    }
	    
		// Check if previous month is December and if so, decrement year
	    if let yearInt = Calendar.current.dateComponents([.year], from: Date()).year {
			if prevMonthName == monthArray[11] {            // if month is December than use previous year
				billingYear = String(yearInt - 1)
			} else {
				billingYear = String(yearInt)
			}
	    }
	    return(prevMonthName, billingYear)
}

// getCurrentQuarter - Returns an integer from 1-4 indicating the current quarter date
//
func getQuarterNum(monthName: String) -> Int {
	var quarterNum: Int = 0
	
	switch monthName {
		case "Jan":
			quarterNum = 1
		case "Feb":
			quarterNum = 1
		case "Mar":
			quarterNum = 1
		case "April":
			quarterNum = 2
		case "May":
			quarterNum = 2
		case "June":
			quarterNum = 2
		case "July":
			quarterNum = 3
		case "Aug":
			quarterNum = 3
		case "Sept":
			quarterNum = 3
		case "Oct":
			quarterNum = 4
		case "Nov":
			quarterNum = 4
		case "Dec":
			quarterNum = 4
		default:
			print("Error: Invalid billing quarter in getQuarterNum for \(monthName)")
			break
		}
	
	return(quarterNum)
}

// findPrevMonthYear finds the year of the previous month.  So the previous month year for Jan 2026 is 2025 but the previous month year for Feb 2026 to Dec 2026 is 2026

func findPrevMonthYear(currentMonth: String, currentYear: String) -> (String, String) {
	    var prevMonthName: String = ""
	    var prevYearName: String = ""
	    var monthNum: Int = 0
	    
	    if currentMonth == "Jan" {
			let prevYear = Int(currentYear) ?? 0
			prevYearName = String(prevYear - 1)
	    } else {
			prevYearName = currentYear
	    }
	    
	    if let index = monthArray.firstIndex(of: currentMonth) {
			if index == 0 {
				monthNum = 11
			} else {
				monthNum = index - 1
			}
			prevMonthName = monthArray[monthNum]
	    }
	    
	    return(prevMonthName, prevYearName)
}

// removeCommas - This function removes all commas from a string
//	Parameters:
//		sourceString - a string to remove commas from
//	Returns:
//		returns the sourceString with the commas removed
//	Throws:
//
func removeCommas(sourceString: String) -> String {
	return(sourceString.replacingOccurrences(of: ",", with: ""))
}

// buildTutorAvailabilityRow - This function reads in the Availability data for a Tutor from the Availability tab on their Timesheet.  The data may not be filled in.
//	Parameters:
//		tutorName -
//		timesheetFileID -
//		tutorStatus -
//		tutorStudentCount -
//	Returns:
//		returns a TutorAvailabilityRow
//	Throws:
//
func buildTutorAvailabilityRow(tutorName: String, timesheetFileID: String, tutorStatus: TutorStatusOption, tutorStudentCount: Int) async throws -> TutorAvailabilityRow {
	var logMessage: String
	
	var tutorAvailability: String = ""
	var mondayAvailability: String = ""
	var tuesdayAvailability: String = ""
	var wednesdayAvailability: String = ""
	var thursdayAvailability: String = ""
	var fridayAvailability: String = ""
	var saturdayAvailability: String = ""
	var sundayAvailability: String = ""
	var mondayLocation: String = ""
	var tuesdayLocation: String = ""
	var wednesdayLocation: String = ""
	var thursdayLocation: String = ""
	var fridayLocation: String = ""
	var saturdayLocation: String = ""
	var sundayLocation: String = ""
	
	var sheetData: SheetData?
	let range = PgmConstants.timesheetAvailabilityDataRange
	// read in the cells containing the Tutor's Availability data from the Timesheet Availability sheet
	do {
		sheetData = try await readSheetCells(fileID: timesheetFileID, range: range, logNote: "Reading Timesheet Availability for \(tutorName)", trackVersion: false)
		// Load the sheet cells into this Timesheet
		if let sheetData = sheetData {
			if sheetData.values.count > 0 {
				if !sheetData.values[0][1].isEmpty {
					tutorAvailability = sheetData.values[0][1]
				} else {
					print("Tutor Availability Not Specified for \(tutorName)")
				}
				
				if sheetData.values.indices.contains(3), sheetData.values[3].indices.contains(0) {
					if sheetData.values[3][0] == "Monday" {
						if sheetData.values.indices.contains(3), sheetData.values[3].indices.contains(1) {
							mondayAvailability = sheetData.values[3][1]
						} else {
//							print("Tutor Monday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(3), sheetData.values[3].indices.contains(2) {
							mondayLocation = sheetData.values[3][2]
						} else {
//							print("Tutor Monday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Monday Availability Data out of Line \(sheetData.values[3][0]) for \(tutorName)")
					}
				}
				
				if sheetData.values.indices.contains(4), sheetData.values[4].indices.contains(0) {
					if sheetData.values[4][0] == "Tuesday" {
						if sheetData.values.indices.contains(4), sheetData.values[4].indices.contains(1) {
							tuesdayAvailability = sheetData.values[4][1]
						} else {
//							print("Tutor Tuesday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(4), sheetData.values[4].indices.contains(2) {
							tuesdayLocation = sheetData.values[4][2]
						} else {
//							print("Tutor Tuesday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Tuesday Availability Data out of Line \(sheetData.values[4][0]) for \(tutorName)")
					}
				}
				
				if sheetData.values.indices.contains(5), sheetData.values[5].indices.contains(0) {
					if sheetData.values[5][0] == "Wednesday" {
						if sheetData.values.indices.contains(5), sheetData.values[5].indices.contains(1) {
							wednesdayAvailability = sheetData.values[5][1]
						} else {
//							print("Tutor Wednesday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(5), sheetData.values[5].indices.contains(2) {
							wednesdayLocation = sheetData.values[5][2]
						} else {
//							print( "Tutor Wednesday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Wednesday Availability Data out of Line \(sheetData.values[5][0]) for \(tutorName)")
					}
				}
				
				if sheetData.values.indices.contains(6), sheetData.values[6].indices.contains(0) {
					if  sheetData.values[6][0] == "Thursday" {
						if sheetData.values.indices.contains(6), sheetData.values[6].indices.contains(1) {
							thursdayAvailability = sheetData.values[6][1]
						} else {
//							print("Tutor Thursday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(6), sheetData.values[6].indices.contains(2) {
							thursdayLocation = sheetData.values[6][2]
						} else {
//							print( "Tutor Thursday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Thursday Availability Data out of Line \(sheetData.values[6][0]) for \(tutorName)")
					}
				}
				
				if sheetData.values.indices.contains(7), sheetData.values[7].indices.contains(0) {
					if sheetData.values[7][0] == "Friday" {
						if sheetData.values.indices.contains(7), sheetData.values[7].indices.contains(1) {
							fridayAvailability = sheetData.values[7][1]
						} else {
//							print("Tutor Friday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(7), sheetData.values[7].indices.contains(2) {
							fridayLocation = sheetData.values[7][2]
						} else {
//							print( "Tutor Friday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Friday Availability Data out of Line \(sheetData.values[7][0]) for \(tutorName)")
					}
				}
				
				if sheetData.values.indices.contains(8), sheetData.values[8].indices.contains(0) {
					if sheetData.values[8][0] == "Saturday" {
						if sheetData.values.indices.contains(8), sheetData.values[8].indices.contains(1) {
							saturdayAvailability = sheetData.values[8][1]
						} else {
//							print("Tutor Saturday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(8), sheetData.values[8].indices.contains(2) {
							saturdayLocation = sheetData.values[8][2]
						} else {
//							print( "Tutor Saturday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Saturday Availability Data out of Line \(sheetData.values[8][0]) for \(tutorName)")
					}
				}
				
				if sheetData.values.indices.contains(9), sheetData.values[9].indices.contains(0) {
					if sheetData.values[9][0] == "Sunday" {
						if sheetData.values.indices.contains(9), sheetData.values[9].indices.contains(1) {
							sundayAvailability = sheetData.values[9][1]
						} else {
//							print("Tutor Sunday Availability Not Specified for \(tutorName)")
						}
						
						if sheetData.values.indices.contains(9), sheetData.values[9].indices.contains(2) {
							sundayLocation = sheetData.values[9][2]
						} else {
//							print( "Tutor Sunday Location Not Specified for \(tutorName)")
						}
					} else {
						print(" Tutor Sunday Availability Data out of Line \(sheetData.values[9][0]) for \(tutorName)")
					}
				}
				
				
			}
		} else {
			
		}
	} catch {
		logMessage = "ERROR: could not read SheetCells for \(tutorName) Timesheet in buildTutorAvailabilityRow"
		print(logMessage)
		await AppLogger.shared.log(logMessage, level: .error)
	}
	
	let tutorAvailabilityRow = TutorAvailabilityRow(tutorName: tutorName, tutorAvailability: tutorAvailability, tutorStatus: tutorStatus, tutorStudentCount: tutorStudentCount, mondayAvailability: mondayAvailability, mondayLocation: mondayLocation, tuesdayAvailability: tuesdayAvailability, tuesdayLocation: tuesdayLocation, wednesdayAvailability: wednesdayAvailability, wednesdayLocation: wednesdayLocation, thursdayAvailability: thursdayAvailability, thursdayLocation: thursdayLocation, fridayAvailability: fridayAvailability, fridayLocation: fridayLocation, saturdayAvailability: saturdayAvailability, saturdayLocation: saturdayLocation, sundayAvailability: sundayAvailability, sundayLocation: sundayLocation)
	
	return tutorAvailabilityRow
}

// validateDateField - This function checks if a Date string (from a Timesheet service entry) is for the month being billed.
//	Parameters:
//		dateField -
//		monthName -
//	Returns:
//		returns a boolean indicating whether the date is for the month being billed
//	Throws:
//
func validateDateField(dateField: String, monthName: String) -> Bool {
	var validDateField: Bool
	
	let firstSlash = dateField.firstIndex(of: "/")!
	
	let monthNumString = dateField.prefix(upTo: firstSlash)
	let monthNum = Int(monthNumString) ?? 0
	if monthArray[monthNum - 1] == monthName {
		validDateField = true
	} else {
		validDateField = false
	}
		
	return(validDateField)
}

// Parse a numeric cell value read from a Google Sheet.  Values written before grouping separators were disabled
// may contain thousands separators (e.g. "1,234.50"), which Double(String) rejects, so strip them and retry.
// Returns 0.0 if the value cannot be parsed.
//
/// Dollars as a Double -> whole cents, so money totals can be compared exactly
func toCents(_ dollars: Double) -> Int { Int((dollars * 100).rounded()) }

/// True if two dollar amounts differ by no more than `allowed` cents.
/// Quarter totals are summed from up to 3 monthly values that were each rounded to cents when stored,
/// so a total can legitimately differ from the stored quarter by 1 cent per month (default 3).
func withinCents(_ a: Double, _ b: Double, allowed: Int = 3) -> Bool { abs(toCents(a) - toCents(b)) <= allowed }

func sheetDouble(_ cellValue: String) -> Double {
	let trimmed = cellValue.trimmingCharacters(in: .whitespaces)
	if let value = Double(trimmed) { return value }
	return Double(trimmed.replacingOccurrences(of: ",", with: "")) ?? 0.0
}
