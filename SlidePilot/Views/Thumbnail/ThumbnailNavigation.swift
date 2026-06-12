//
//  ThumbnailNavigation.swift
//  SlidePilot
//
//  Created by Pascal Braband on 31.03.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import PDFKit


protocol ThumbnailNavigationDelegate: NSObject {
    func didSelectThumbnail(at index: Int)
}

class ThumbnailNavigation: NSView {

    weak var delegate: ThumbnailNavigationDelegate?

    var searchContainer: NSView!
    var searchField: NSTextField!
    
    var scrollView: NSScrollView!
    var tableView: NSTableView!
    
    // Colors
    let mainBackgroundColor = NSColor(white: 0.12, alpha: 1.0)
    let searchBackgroundColor = NSColor.black

    private var lastLayoutWidth: CGFloat = 0


    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    func setup() {
        self.wantsLayer = true
        self.layer?.backgroundColor = mainBackgroundColor.cgColor
        
        // Shadow
        self.shadow = NSShadow()
        self.layer?.shadowOpacity = 1.0
        self.layer?.shadowColor = .black
        self.layer?.shadowOffset = NSMakeSize(0, 0)
        self.layer?.shadowRadius = 20
        
        // Search Field Container
        searchContainer = NSView(frame: .zero)
        searchContainer.translatesAutoresizingMaskIntoConstraints = false
        searchContainer.wantsLayer = true
        searchContainer.layer?.backgroundColor = searchBackgroundColor.cgColor
        self.addSubview(searchContainer)
        self.addConstraints([NSLayoutConstraint(item: searchContainer!, attribute: .left, relatedBy: .equal, toItem: self, attribute: .left, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: searchContainer!, attribute: .top, relatedBy: .equal, toItem: self, attribute: .top, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: searchContainer!, attribute: .right, relatedBy: .equal, toItem: self, attribute: .right, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: searchContainer!, attribute: .height, relatedBy: .equal, toItem: nil, attribute: .notAnAttribute, multiplier: 1.0, constant: 40.0)])
        
        // Search Field
        searchField = NSTextField(frame: .zero)
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.isBordered = false
        searchField.isBezeled = true
        searchField.bezelStyle = .roundedBezel
        searchField.isEditable = true
        searchField.isSelectable = true
        searchField.cell?.isScrollable = true
        searchField.alignment = .right
        searchField.delegate = self
        searchContainer.addSubview(searchField)
        searchContainer.addConstraints([
            NSLayoutConstraint(item: searchField!, attribute: .right, relatedBy: .equal, toItem: searchContainer!, attribute: .right, multiplier: 1.0, constant: -15.0),
            NSLayoutConstraint(item: searchField!, attribute: .centerY, relatedBy: .equal, toItem: searchContainer!, attribute: .centerY, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: searchField!, attribute: .width, relatedBy: .equal, toItem: nil, attribute: .notAnAttribute, multiplier: 1.0, constant: 50.0)])
        
        // Scroll View
        scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        if #available(OSX 10.14, *) {
            scrollView.appearance = NSAppearance(named: .darkAqua)
        }
        self.addSubview(scrollView)
        self.addConstraints([NSLayoutConstraint(item: scrollView!, attribute: .top, relatedBy: .equal, toItem: searchContainer, attribute: .bottom, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: scrollView!, attribute: .right, relatedBy: .equal, toItem: self, attribute: .right, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: scrollView!, attribute: .bottom, relatedBy: .equal, toItem: self, attribute: .bottom, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: scrollView!, attribute: .left, relatedBy: .equal, toItem: self, attribute: .left, multiplier: 1.0, constant: 0.0)])
        
        // Table View
        tableView = NSTableView()
        tableView.headerView = nil
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = .clear
        scrollView.documentView = tableView
        if #available(OSX 10.13, *) {
            tableView.usesAutomaticRowHeights = true
        }
        tableView.intercellSpacing = NSSize(width: 0.0, height: 20.0)
        tableView.selectionHighlightStyle = .none
        tableView.rowHeight = 50.0
        
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(rawValue: "col"))
        col.minWidth = 100
        tableView.addTableColumn(col)
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle

        // Subscribe to page changes
        PageController.subscribe(target: self, action: #selector(pageDidChange(_:)))
        
        // Subscribe to document changes
        DocumentController.subscribeDidOpenDocument(target: self, action: #selector(documentDidChange(_:)))
        
        // Subscribe to display changes
        DisplayController.subscribeNotesPosition(target: self, action: #selector(notesPositionDidChange))
    }
    



    override func layout() {
        super.layout()
        guard bounds.width != lastLayoutWidth else { return }
        lastLayoutWidth = bounds.width
        sizeTableToFit()
    }


    func sizeTableToFit() {
        tableView.sizeLastColumnToFit()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            // Invalidate every row, not just visible ones: off-screen rows otherwise
            // keep stale cached automatic heights and stay the old size when scrolled to.
            // Safe/cheap here because layout()'s width-change guard only calls this on a
            // discrete panel-width change (i.e. a thumbnail size preset switch).
            let rowCount = self.tableView.numberOfRows
            guard rowCount > 0 else { return }
            let allRows = IndexSet(integersIn: 0..<rowCount)
            NSAnimationContext.beginGrouping()
            NSAnimationContext.current.duration = 0
            self.tableView.noteHeightOfRows(withIndexesChanged: allRows)
            NSAnimationContext.endGrouping()
        }
    }


    // MARK: - Thumbnail UI Manipulation
    
    private(set) var currentSelection: Int = -1
    
    /**
     Selects the thumbnail at the given index.
     
     - parameters:
        - index: Can be any `Int`, if the index is too high, the last thumbnail will be selected.
        - scrollVisible: If set to true, the scroll view will scroll to make the thumbnail visible.
     */
    public func selectThumbnail(at index: Int, scrollVisible: Bool) {
        // Get thumbnail for index (prevent selecting too high index and prevent selecting when there are no pages at all)
        let pageCount = DocumentController.pageCount
        guard pageCount > 0 else { return }
        // Lower bound 0, upper bound pageCount
        let safeIndex = max(min(index, pageCount-1), 0)
        
        // Remove highlight from thumbnail
        cleanHighlight()
        
        // Save previous selection index
        let previousSelection = currentSelection > pageCount-1 ? -1 : currentSelection
        
        // Update previous (remove selection) and current (add selection) thumbnail cells
        currentSelection = safeIndex
        if previousSelection >= 0,
            let previousCell = tableView.view(atColumn: 0, row: previousSelection, makeIfNecessary: true),
            let previousThumbnail = previousCell.subviews[0] as? ThumbnailView {
            DispatchQueue.main.async {
                previousThumbnail.deselectPrimary()
            }
        }
        
        if let currentCell = tableView.view(atColumn: 0, row: currentSelection, makeIfNecessary: true),
            let currentThumbnail = currentCell.subviews[0] as? ThumbnailView {
            DispatchQueue.main.async {
                currentThumbnail.selectPrimary()
            }
        }
        
        // Update the searchField (use the unsafe index)
        // (It might happen, that the user enters a too high index, then his text will be replaced immideately, not nice)
        searchField.stringValue = "\(index+1)"
        
        // Scroll to top of thumbnail if flag is set
        if scrollVisible {
            tableView.scrollRowToVisible(safeIndex)
        }
    }
    
    
    private(set) var currentHighlight: Int?
    
    /**
    Highlight the thumbnail at index if found and scrolls to its position.
    
    - parameters:
       - index: Can be any `Int`, if the index is too high, the last thumbnail will be selected.
        - scrollVisible: If set to true, the scroll view will scroll to make the thumbnail visible.
    */
    private func highlightThumbnail(at index: Int, scrollVisible: Bool) {
        // Get thumbnail for index (prevent selecting too high index and prevent selecting when there are no pages at all)
        let pageCount = DocumentController.pageCount
        guard pageCount > 0 else { return }
        // Lower bound 0, upper bound pageCount
        let safeIndex = max(min(index, pageCount-1), 0)
        
        // Update previous (remove highlight) and current (add highlight) thumbnail cells
        cleanHighlight(restoreSelection: true)
        
        currentHighlight = safeIndex
        if let current = currentHighlight,
            let currentCell = tableView.view(atColumn: 0, row: current, makeIfNecessary: true),
            let currentThumbnail = currentCell.subviews[0] as? ThumbnailView {
            DispatchQueue.main.async {
                currentThumbnail.selectSecondary()
            }
        }
        
        // Scroll to top of thumbnail if flag is set
        if scrollVisible && currentHighlight != nil {
            tableView.scrollRowToVisible(currentHighlight!)
        }
    }
    
    
    /**
     Removes highlight from `currentHighlight`.
     
     - parameters:
        - restoreSelection: Selects thumbnail as primary, if it was primary before
     */
    private func cleanHighlight(restoreSelection: Bool = false) {
        if let current = currentHighlight,
            // Deselect secondary from current highlight
            let currentCell = tableView.view(atColumn: 0, row: current, makeIfNecessary: true),
            let currentThumbnail = currentCell.subviews[0] as? ThumbnailView {
            DispatchQueue.main.async {
                // If highlight was on current selection, then select again
                if restoreSelection, current == self.currentSelection {
                    currentThumbnail.selectPrimary()
                }
                // Just remove highlight otherwise
                else {
                    currentThumbnail.deselectSecondary()
                }
            }
        }
        currentHighlight = nil
    }
    
    
    
    
    // MARK: - Control Handlers
    
    @objc private func pageDidChange(_ notification: Notification) {
        selectThumbnail(at: PageController.currentPage, scrollVisible: true)
    }
    
    
    @objc func documentDidChange(_ notification: Notification) {
        tableView.reloadData()
        selectThumbnail(at: 0, scrollVisible: true)
    }
    
    
    @objc func notesPositionDidChange(_ notification: Notification) {
        tableView.reloadData()
        selectThumbnail(at: currentSelection, scrollVisible: true)
    }
    
}




private let thumbnailCellIdentifier = NSUserInterfaceItemIdentifier("ThumbnailCell")

extension ThumbnailNavigation: NSTableViewDelegate {

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell: NSTableCellView
        let thumbnail: ThumbnailView

        if let reused = tableView.makeView(withIdentifier: thumbnailCellIdentifier, owner: self) as? NSTableCellView,
           let existingThumbnail = reused.subviews.first as? ThumbnailView {
            // Reuse existing cell — remove old per-page aspect ratio constraint
            cell = reused
            thumbnail = existingThumbnail
            let aspectConstraints = cell.constraints.filter {
                ($0.firstItem as? ThumbnailView) === thumbnail &&
                $0.firstAttribute == .height &&
                ($0.secondItem as? ThumbnailView) === thumbnail &&
                $0.secondAttribute == .width
            }
            cell.removeConstraints(aspectConstraints)
        } else {
            // First use: create cell and thumbnail with all permanent constraints
            thumbnail = ThumbnailView(frame: .zero)
            thumbnail.translatesAutoresizingMaskIntoConstraints = false

            cell = NSTableCellView()
            cell.translatesAutoresizingMaskIntoConstraints = false
            cell.identifier = thumbnailCellIdentifier
            cell.addSubview(thumbnail)
            cell.addConstraints([
                NSLayoutConstraint(item: thumbnail, attribute: .left, relatedBy: .equal, toItem: cell, attribute: .left, multiplier: 1.0, constant: 0.0),
                NSLayoutConstraint(item: thumbnail, attribute: .right, relatedBy: .equal, toItem: cell, attribute: .right, multiplier: 1.0, constant: -20.0)
            ])
            if #available(OSX 10.13, *) {
                cell.addConstraints([
                    NSLayoutConstraint(item: thumbnail, attribute: .top, relatedBy: .equal, toItem: cell, attribute: .top, multiplier: 1.0, constant: 0.0),
                    NSLayoutConstraint(item: thumbnail, attribute: .bottom, relatedBy: .equal, toItem: cell, attribute: .bottom, multiplier: 1.0, constant: 0.0)
                ])
            }
        }

        // Update content (runs on both new and reused cells)
        thumbnail.page.setDocument(DocumentController.document, mode: DisplayController.notesPosition.displayModeForPresentation(), at: row)
        thumbnail.canvas.drawing = DocumentController.drawings[row] ?? Drawing()
        thumbnail.label.stringValue = "\(row+1)"

        // Add per-page aspect ratio constraint
        if let page = thumbnail.page.pdfDocument?.page(at: thumbnail.page.currentPage) {
            var pageFrame = page.bounds(for: .cropBox)
            if page.rotation == 270 || page.rotation == 90 {
                pageFrame = CGRect(x: pageFrame.minX, y: pageFrame.minY, width: pageFrame.height, height: pageFrame.width)
            }
            // ratioFix is a try-and-error value
            let ratioFix: CGFloat = 60.0
            let aspectRatio = pageFrame.height / (pageFrame.width + ratioFix)
            cell.addConstraint(NSLayoutConstraint(item: thumbnail, attribute: .height, relatedBy: .equal, toItem: thumbnail, attribute: .width, multiplier: aspectRatio, constant: 0))
        } else {
            cell.addConstraint(NSLayoutConstraint(item: thumbnail, attribute: .height, relatedBy: .equal, toItem: nil, attribute: .notAnAttribute, multiplier: 1.0, constant: 100))
        }

        // Restore selection state
        if row == currentSelection {
            thumbnail.selectPrimary()
        } else if row == currentHighlight {
            thumbnail.selectSecondary()
        } else {
            thumbnail.selectedPrimary = false
            thumbnail.selectedSecondary = false
            thumbnail.borderLayer.borderColor = thumbnail.borderColor.cgColor
            thumbnail.borderLayer.borderWidth = thumbnail.borderWidth
        }

        return cell
    }
    
    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        if #available(OSX 10.13, *) {
            return 120.0
        } else {
            // Calculate row height for specific page
            if let document = DocumentController.document,
                let pageBounds = RenderCache.shared.getPage(at: 0, for: document, mode: DisplayController.notesPosition.displayModeForPresentation(), priority: .background)?.size {
                let colWidth = tableView.tableColumns.first?.width ?? tableView.bounds.width
            let tableWidth = max(colWidth - 20.0, 10.0)
                return pageBounds.height * (tableWidth / pageBounds.width)
            } else {
                return 120.0
            }
        }
    }
    
    
    func tableViewSelectionDidChange(_ notification: Notification) {
        guard let tableView = notification.object as? NSTableView else { return }
        PageController.selectPage(at: tableView.selectedRow, sender: self)
    }
    
    
    func tableView(_ tableView: NSTableView, shouldTypeSelectFor event: NSEvent, withCurrentSearch searchString: String?) -> Bool {
        false
    }
    
    
    override func keyDown(with event: NSEvent) {
        // Get the typed key and insert it in the searchField
        guard let input = event.characters,
            input.first?.isLetter ?? false || input.first?.isNumber ?? false
            else {
                // Forward event
                super.keyDown(with: event)
                return
        }
        
        // When a key is pressed, select the searchField
        searchField.becomeFirstResponder()
        
        searchField.stringValue = input
        
        // Deselect searchField text and locate the cursor at the correct position
        searchField.currentEditor()?.selectedRange = NSRange(location: input.count, length: 0)
        
        // Notify, that the searchField input has changed
        searchStringEntered(input)
    }
}




extension ThumbnailNavigation: NSTableViewDataSource {
    func numberOfRows(in tableView: NSTableView) -> Int {
        return DocumentController.pageCount
    }
}



extension ThumbnailNavigation: NSTextFieldDelegate {
    
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if (commandSelector == #selector(NSResponder.insertNewline(_:))) {
            // Select currently highlighted thumbnail on ENTER
            guard let index = currentHighlight else { return false }
            PageController.selectPage(at: index, sender: self)
            
            // Select the text in the searchField, so user can continue changing input quickly
            textView.selectAll(nil)
            
            return true
        }
        return false
    }
    
    
    func controlTextDidChange(_ obj: Notification) {
        guard let textField = obj.object as? NSTextField else { return }
        if textField == searchField {
            searchStringEntered(textField.stringValue)
        }
    }
    
    
    func searchStringEntered(_ searchString: String) {
        // If numbers were entered, find page with this number
        if let index = Int(searchString) {
            highlightThumbnail(at: index-1, scrollVisible: true)
        }
        // Otherwise clean highlight
        else {
            cleanHighlight(restoreSelection: true)
        }
        // TODO: If not a number, search for text on pages
        // Asynchronously find text in PDF using beginFindString
    }
}
