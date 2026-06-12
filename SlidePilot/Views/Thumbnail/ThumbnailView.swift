//
//  ThumbnailView.swift
//  SlidePilot
//
//  Created by Pascal Braband on 31.03.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import PDFKit


class ThumbnailView: ClipfreeView {

    var page: PDFPageView!
    var canvas: CanvasView!
    var label: NSTextField!

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }


    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }


    private func setup() {
        page = PDFPageView(frame: .zero)
        page.areLinksEnabled = false
        page.translatesAutoresizingMaskIntoConstraints = false
        page.wantsLayer = true

        canvas = CanvasView(drawing: Drawing())
        canvas.translatesAutoresizingMaskIntoConstraints = false
        canvas.allowsDrawing = false

        label = NSTextField(frame: .zero)
        label.translatesAutoresizingMaskIntoConstraints = false
        label!.font = NSFont.systemFont(ofSize: 10.0, weight: .regular)
        label!.alignment = .center
        label!.isEditable = false
        label!.isSelectable = false
        label!.isBordered = false
        label!.drawsBackground = false
        label!.textColor = .white

        label.addConstraint(NSLayoutConstraint(item: label!, attribute: .width, relatedBy: .equal, toItem: nil, attribute: .notAnAttribute, multiplier: 1.0, constant: 25.0))

        page.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(rawValue: 250.0), for: .horizontal)
        page.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(rawValue: 250.0), for: .vertical)

        self.addSubview(page)
        self.addSubview(canvas)
        self.addSubview(label)
        self.addConstraints([
            NSLayoutConstraint(item: label!, attribute: .left, relatedBy: .equal, toItem: self, attribute: .left, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: label!, attribute: .bottom, relatedBy: .equal, toItem: self, attribute: .bottom, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: label!, attribute: .right, relatedBy: .equal, toItem: page, attribute: .left, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: page!, attribute: .top, relatedBy: .equal, toItem: self, attribute: .top, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: page!, attribute: .right, relatedBy: .equal, toItem: self, attribute: .right, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: page!, attribute: .bottom, relatedBy: .equal, toItem: self, attribute: .bottom, multiplier: 1.0, constant: 0.0),

            NSLayoutConstraint(item: canvas!, attribute: .left, relatedBy: .equal, toItem: page!, attribute: .left, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: canvas!, attribute: .right, relatedBy: .equal, toItem: page!, attribute: .right, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: canvas!, attribute: .top, relatedBy: .equal, toItem: page!, attribute: .top, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: canvas!, attribute: .bottom, relatedBy: .equal, toItem: page!, attribute: .bottom, multiplier: 1.0, constant: 0.0)
        ])

        // Persistent border layer — no subview add/remove needed
        let bl = CALayer()
        bl.borderColor = borderColor.cgColor
        bl.borderWidth = borderWidth
        bl.cornerRadius = 3.0
        bl.zPosition = 1
        page.layer?.addSublayer(bl)
        borderLayer = bl
    }


    override func layout() {
        super.layout()
        guard borderLayer != nil, page != nil else { return }
        let imageFrame = page.imageRect()
        guard !imageFrame.isEmpty else { return }
        let frame = imageFrame.insetBy(dx: -borderWidth, dy: min(0, -borderWidth))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        borderLayer.frame = frame
        CATransaction.commit()
    }


    // MARK: - Border

    var borderLayer: CALayer!

    let borderColor = NSColor(white: 0.6, alpha: 1.0)
    var borderWidth: CGFloat = 1.0


    let selectionPrimaryBorderColor = NSColor(red: 238.0/255.0, green: 175.0/255.0, blue: 25.0/255.0, alpha: 1.0)
    var selectionPrimaryBorderWidth: CGFloat = 3.0
    var selectedPrimary = false
    func selectPrimary() {
        borderLayer.borderColor = selectionPrimaryBorderColor.cgColor
        borderLayer.borderWidth = selectionPrimaryBorderWidth
        selectedPrimary = true
        selectedSecondary = false
    }


    let selectionSecondaryBorderColor = NSColor(red: 52.0/255.0, green: 149.0/255.0, blue: 242.0/255.0, alpha: 1.0)
    var selectionSecondaryBorderWidth: CGFloat = 3.0
    var selectedSecondary = false
    func selectSecondary() {
        borderLayer.borderColor = selectionSecondaryBorderColor.cgColor
        borderLayer.borderWidth = selectionSecondaryBorderWidth
        selectedSecondary = true
        selectedPrimary = false
    }


    func deselectPrimary() {
        if selectedPrimary {
            borderLayer.borderColor = borderColor.cgColor
            borderLayer.borderWidth = borderWidth
            selectedPrimary = false
        }
    }


    func deselectSecondary() {
        if selectedSecondary {
            borderLayer.borderColor = borderColor.cgColor
            borderLayer.borderWidth = borderWidth
            selectedSecondary = false
        }
    }
}
