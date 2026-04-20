import SwiftUI

struct UsageSelectionView: View {
    @Environment(SettingsModel.self) var settings
    let onDone: () -> Void
    
    @State private var selected: UsageProfile? = nil
    @State private var appeared = false
    
    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.09).ignoresSafeArea()
            EllipticalGradient(
                colors: [Color(red: 1.0, green: 0.6, blue: 0.1).opacity(0.15), .clear],
                center: .topLeading
            ).ignoresSafeArea()
            
            VStack(spacing: 0) {
                Spacer()
                
                // Ícono
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.2), .clear],
                            center: .center, startRadius: 20, endRadius: 70
                        ))
                        .frame(width: 140, height: 140)
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 36, weight: .thin))
                        .foregroundStyle(LinearGradient(
                            colors: [Color(red: 1.0, green: 0.75, blue: 0.4),
                                     Color(red: 1.0, green: 0.4, blue: 0.55)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                }
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.8)
                .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.1), value: appeared)
                
                Spacer().frame(height: 28)
                
                // Título
                VStack(spacing: 10) {
                    Text("onboarding.usage.title")
                        .font(.system(size: 28, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .tracking(-0.5)
                        .multilineTextAlignment(.center)
                    
                    Text("onboarding.usage.subtitle")
                        .font(.system(size: 14, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.2), value: appeared)
                .padding(.horizontal, 32)
                
                Spacer().frame(height: 36)
                
                // Cards de selección
                VStack(spacing: 12) {
                    ForEach(UsageProfile.allCases) { profile in
                        UsageProfileCard(
                            profile: profile,
                            isSelected: selected == profile
                        ) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selected = profile
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 20)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.3), value: appeared)
                
                Spacer()
                
                // Botón continuar
                VStack(spacing: 12) {
                    Button {
                        if let profile = selected {
                            applyProfile(profile)
                        }
                        onDone()
                    } label: {
                        HStack(spacing: 10) {
                            Text(selected == nil ? "onboarding.usage.skip" : "onboarding.usage.continue")
                                .font(.system(size: 16, weight: .semibold))
                            if selected != nil {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .background(
                            Group {
                                if selected != nil {
                                    LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.55, blue: 0.05),
                                                 Color(red: 0.95, green: 0.3, blue: 0.3)],
                                        startPoint: .leading, endPoint: .trailing
                                    )
                                } else {
                                    Color.white.opacity(0.08)
                                }
                            }
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(
                            color: selected != nil
                                ? Color(red: 1.0, green: 0.4, blue: 0.1).opacity(0.4)
                                : .clear,
                            radius: 16, x: 0, y: 8
                        )
                    }
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selected)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 52)
                .opacity(appeared ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.4), value: appeared)
            }
        }
        .onAppear { appeared = true }
    }
    
    private func applyProfile(_ profile: UsageProfile) {
        settings.activeTemplate = profile.suggestedTemplate
        
        switch profile {
        case .travel:
            settings.fontSize = .large
            settings.textPosition = .bottom
            settings.includeCountry = true
            settings.includeDate = true
            settings.fontName = "Georgia"
            
        case .realEstate:
            settings.fontSize = .medium
            settings.textPosition = .bottom
            settings.includeCountry = false
            settings.includeDate = false
            settings.fontName = "Avenir-Book"
            
        case .socialMedia:
            settings.fontSize = .large
            settings.textPosition = .bottom
            settings.includeCountry = false
            settings.includeDate = false
            settings.fontName = "HelveticaNeue"
            
        case .work:
            settings.fontSize = .small
            settings.textPosition = .bottom
            settings.includeCountry = false
            settings.includeDate = true
            settings.fontName = "HelveticaNeue"
        }
    }
}

// MARK: - UsageProfileCard

private struct UsageProfileCard: View {
    let profile: UsageProfile
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Ícono
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isSelected
                              ? Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.25)
                              : Color.white.opacity(0.08))
                        .frame(width: 48, height: 48)
                    Image(systemName: profile.icon)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(isSelected
                                         ? Color(red: 1.0, green: 0.75, blue: 0.4)
                                         : .white.opacity(0.5))
                }
                
                // Texto
                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.label)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(profile.description)
                        .font(.system(size: 13, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                }
                
                Spacer()
                
                // Check
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected
                                     ? Color(red: 1.0, green: 0.75, blue: 0.4)
                                     : .white.opacity(0.2))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected
                          ? Color(red: 1.0, green: 0.55, blue: 0.1).opacity(0.1)
                          : Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isSelected
                                    ? Color(red: 1.0, green: 0.6, blue: 0.2)
                                    : Color.white.opacity(0.08),
                                    lineWidth: isSelected ? 1.5 : 0.5)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
