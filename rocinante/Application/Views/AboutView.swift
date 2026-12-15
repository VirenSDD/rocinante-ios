//
//  AboutView.swift
//  rocinante
//
//  "Acerca de Rocinante" (T20, 1.0 scope: no tip jar). Version, a short
//  description, contact, privacy and support links, and credits for the
//  bundled scene. Reached from the catalog toolbar.
//

import SwiftUI
import UIKit

/// Public addresses shown in the app; the same URLs go in App Store Connect.
enum AppLinks {
    static let supportEmail = "virendhanwani@gmail.com"
    static let support = URL(string: "https://virensdd.github.io/rocinante-ios/")!
    static let privacyPolicy = URL(string: "https://virensdd.github.io/rocinante-ios/privacy.html")!
    static let sourceCode = URL(string: "https://github.com/VirenSDD/rocinante-ios")!

    /// A pre-filled feedback email: app and system versions only, nothing personal.
    static func feedbackMail(version: String, system: String, device: String) -> URL {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Rocinante \(version)"),
            URLQueryItem(name: "body", value: "\n\n—\nRocinante \(version) · \(system) · \(device)")
        ]
        return components.url!
    }
}

struct AboutView: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    header
                        .listRowBackground(Color.clear)
                }

                Section {
                    Link(destination: AppLinks.feedbackMail(version: versionText,
                                                           system: systemText,
                                                           device: UIDevice.current.model)) {
                        Label("Enviar comentarios", systemImage: "envelope")
                    }
                    .accessibilityHint("Abre tu app de correo con un mensaje para el autor")
                    LabeledContent("Correo", value: AppLinks.supportEmail)
                        .textSelection(.enabled)
                    Link(destination: AppLinks.support) {
                        Label("Ayuda y preguntas frecuentes", systemImage: "questionmark.circle")
                    }
                } header: {
                    SectionTitle("Contacto")
                }

                Section {
                    Text("Rocinante no recoge ningún dato. Tus guiones se quedan en este dispositivo y el reconocimiento de voz se hace en él, sin conexión.")
                        .font(.callout)
                        .foregroundStyle(Color(.secondaryText))
                    Link(destination: AppLinks.privacyPolicy) {
                        Label("Política de privacidad", systemImage: "hand.raised")
                    }
                } header: {
                    SectionTitle("Privacidad")
                }

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Don Quijote — Los molinos y el vizcaíno")
                            .font(.callout.weight(.semibold))
                        Text("Adaptación de Miguel de Cervantes, Don Quijote de la Mancha, primera parte, capítulo VIII (dominio público), en ortografía moderna. Las intervenciones de la señora del coche son nuevas.")
                            .font(.footnote)
                            .foregroundStyle(Color(.secondaryText))
                    }
                    .accessibilityElement(children: .combine)
                    Link(destination: AppLinks.sourceCode) {
                        Label("Código fuente", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    LabeledContent("Licencia", value: "MIT")
                } header: {
                    SectionTitle("Créditos")
                }
            }
            .navigationTitle("Acerca de")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image("AboutIcon")
                .resizable()
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityHidden(true)
            Text("Rocinante")
                .font(.title2.weight(.semibold))
            Text("Versión \(versionText)")
                .font(.footnote)
                .foregroundStyle(Color(.secondaryText))
            Text("Ensaya tu papel: Rocinante lee a los demás personajes y te escucha a ti.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(.secondaryText))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// "1.0 (1)" from the bundle.
    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    private var systemText: String {
        "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }
}

#Preview {
    AboutView()
}
