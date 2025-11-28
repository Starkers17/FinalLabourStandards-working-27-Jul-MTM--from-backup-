import SwiftUI

struct PrivacyProtectionOverlay: View {
    @Binding var isVisible: Bool
    let progress: Double
    
    var body: some View {
        if isVisible {
            ZStack {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                
                VStack(spacing: 20) {
                    Image(systemName: "shield.checkmark.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text("Applying Privacy Protection")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.black)
                    
                    Text("Blurring faces in video...")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                    
                    ProgressView(value: progress)
                        .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                        .frame(width: 200)
                    
                    Text("This ensures worker privacy compliance")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(40)
                .background(Color.white)
                .cornerRadius(20)
                .shadow(radius: 20)
                .padding(.horizontal, 40)
            }
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.3), value: isVisible)
        }
    }
}

#Preview {
    PrivacyProtectionOverlay(isVisible: .constant(true), progress: 0.6)
} 