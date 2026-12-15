//
//  SectionTitle.swift
//  rocinante
//
//  Header text for form and list sections. The system's own grey falls
//  short of the 4.5:1 contrast the app aims for.
//

import SwiftUI

struct SectionTitle: View {

    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .foregroundStyle(Color(.secondaryText))
    }
}
