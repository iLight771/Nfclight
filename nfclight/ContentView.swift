import SwiftUI

struct ContentView: View {
    @StateObject private var nfcManager = NFCManager()
    @State private var writeText: String = "Привет из nfclight!"
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Статус
                Text(nfcManager.statusMessage)
                    .padding()
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)
                
                // Результат чтения
                if let result = nfcManager.lastResult {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Тип: \(result.type)")
                        Text("UID: \(result.uid)")
                        Text("Данные: \(result.ndefText)")
                        if let locked = result.isLocked {
                            Text(locked ? "Статус: 🔒 Заблокирована" : "Статус: 🔓 Открыта")
                                .foregroundColor(locked ? .red : .green)
                        }
                    }
                    .padding()
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(10)
                }
                
                Spacer()
                
                // Поле ввода для записи
                TextField("Текст для записи", text: $writeText)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .padding(.horizontal)
                
                // Кнопки
                VStack(spacing: 15) {
                    Button(action: {
                        nfcManager.startSession(action: .read)
                    }) {
                        Label("Сканировать", systemImage: "wave.3.right")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.blue)
                    
                    Button(action: {
                        nfcManager.startSession(action: .write(writeText))
                    }) {
                        Label("Записать", systemImage: "square.and.pencil")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    
                    // НОВАЯ КНОПКА ОЧИСТКИ
                    Button(action: {
                        nfcManager.startSession(action: .erase)
                    }) {
                        Label("Очистить метку", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                    
                    Button(action: {
                        nfcManager.startSession(action: .lock)
                    }) {
                        Label("Заблокировать (Опасно!)", systemImage: "lock.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
                .padding()
                .disabled(nfcManager.isScanning)
            }
            .navigationTitle("nfclight")
        }
    }
}
