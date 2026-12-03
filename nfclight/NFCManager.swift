import Foundation
import CoreNFC

struct NFCScanResult: Identifiable {
    let id = UUID()
    let type: String
    let uid: String
    let ndefText: String
    let isLocked: Bool?
}

class NFCManager: NSObject, ObservableObject, NFCTagReaderSessionDelegate {
    
    @Published var lastResult: NFCScanResult?
    @Published var statusMessage: String = "Готов к сканированию"
    @Published var isScanning: Bool = false
    
    private var session: NFCTagReaderSession?
    private var currentAction: Action = .read
    
    enum Action {
        case read
        case write(String)
        case lock
        case erase // <--- НОВОЕ ДЕЙСТВИЕ
    }
    
    func startSession(action: Action) {
        guard NFCTagReaderSession.readingAvailable else {
            self.statusMessage = "NFC недоступен на этом устройстве"
            return
        }
        
        self.currentAction = action
        self.isScanning = true
        self.statusMessage = "Поднесите метку к iPhone..."
        
        session = NFCTagReaderSession(pollingOption: [.iso14443], delegate: self, queue: nil)
        session?.alertMessage = "Поднесите метку"
        session?.begin()
    }
    
    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard let tag = tags.first else { return }
        
        session.connect(to: tag) { [weak self] error in
            guard let self = self else { return }
            if let error = error {
                session.invalidate(errorMessage: "Ошибка подключения: \(error.localizedDescription)")
                return
            }
            
            switch tag {
            case .miFare(let mifareTag):
                self.handleMiFareTag(mifareTag, session: session)
            default:
                session.invalidate(errorMessage: "Неподдерживаемый тип метки")
            }
        }
    }
    
    private func handleMiFareTag(_ tag: NFCMiFareTag, session: NFCTagReaderSession) {
        let uidString = tag.identifier.map { String(format: "%02X", $0) }.joined()
        
        switch currentAction {
        case .read:
            readTag(tag, uid: uidString, session: session)
        case .write(let text):
            writeTag(tag, uid: uidString, text: text, session: session)
        case .lock:
            lockTag(tag, uid: uidString, session: session)
        case .erase: // <--- НОВЫЙ ВЫЗОВ
            eraseTag(tag, uid: uidString, session: session)
        }
    }
    
    private func readTag(_ tag: NFCMiFareTag, uid: String, session: NFCTagReaderSession) {
        tag.queryNDEFStatus { status, capacity, error in
            var text = "Нет данных NDEF"
            var isLocked: Bool? = nil
            
            if let error = error {
                text = "Ошибка: \(error.localizedDescription)"
            } else {
                isLocked = (status == .readOnly)
            }
            
            tag.readNDEF { message, error in
                if let message = message {
                    text = message.records.compactMap { record in
                        String(data: record.payload, encoding: .utf8)
                    }.joined(separator: "\n")
                }
                
                DispatchQueue.main.async {
                    self.lastResult = NFCScanResult(type: "MiFare", uid: uid, ndefText: text, isLocked: isLocked)
                    self.statusMessage = "Чтение завершено"
                    self.isScanning = false
                    session.invalidate()
                }
            }
        }
    }
    
    private func writeTag(_ tag: NFCMiFareTag, uid: String, text: String, session: NFCTagReaderSession) {
        guard let payload = text.data(using: .utf8) else {
            session.invalidate(errorMessage: "Ошибка кодирования текста")
            return
        }
        
        let record = NFCNDEFPayload(format: .nfcWellKnown, type: Data("T".utf8), identifier: Data(), payload: payload)
        let message = NFCNDEFMessage(records: [record])
        
        tag.writeNDEF(message) { error in
            DispatchQueue.main.async {
                if let error = error {
                    self.statusMessage = "Ошибка записи: \(error.localizedDescription)"
                } else {
                    self.statusMessage = "Данные успешно записаны"
                    self.lastResult = NFCScanResult(type: "MiFare", uid: uid, ndefText: text, isLocked: false)
                }
                self.isScanning = false
                session.invalidate()
            }
        }
    }
    
    // НОВЫЙ МЕТОД: Очистка метки (запись пустого NDEF)
    private func eraseTag(_ tag: NFCMiFareTag, uid: String, session: NFCTagReaderSession) {
        let emptyMessage = NFCNDEFMessage(records: [])
        
        tag.writeNDEF(emptyMessage) { error in
            DispatchQueue.main.async {
                if let error = error {
                    self.statusMessage = "Ошибка очистки: \(error.localizedDescription)"
                } else {
                    self.statusMessage = "Метка успешно очищена"
                    self.lastResult = NFCScanResult(type: "MiFare", uid: uid, ndefText: "Пусто", isLocked: false)
                }
                self.isScanning = false
                session.invalidate()
            }
        }
    }
    
    private func lockTag(_ tag: NFCMiFareTag, uid: String, session: NFCTagReaderSession) {
        let lockCommand = Data([0xA2, 0x02, 0x00, 0x00, 0xFF, 0xFF])
        
        tag.sendMiFareCommand(commandPacket: lockCommand) { response, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.statusMessage = "Ошибка блокировки: \(error.localizedDescription)"
                } else {
                    self.statusMessage = "Метка успешно заблокирована (необратимо)"
                    self.lastResult = NFCScanResult(type: "MiFare", uid: uid, ndefText: "ЗАБЛОКИРОВАНО", isLocked: true)
                }
                self.isScanning = false
                session.invalidate()
            }
        }
    }
    
    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}
    
    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        DispatchQueue.main.async {
            self.isScanning = false
            if let readerError = error as? NFCReaderError, readerError.code != .readerSessionInvalidationErrorUserCanceled {
                self.statusMessage = "Сессия завершена: \(error.localizedDescription)"
            }
        }
        self.session = nil
    }
}
