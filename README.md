# nfclight

Легкое приложение для iOS (CoreNFC) для работы с NFC-метками.
Умеет: читать NDEF, писать NDEF, блокировать (Lock) метки NTAG.

## Функции
- [x] Чтение NDEF (текст, ссылки)
- [x] Запись NDEF
- [x] Блокировка (Lock) — **необратимо**

## Сборка
1. Откройте `nfclight.xcodeproj` в Xcode.
2. В `Signing & Capabilities` добавьте **Near Field Communication Tag Reading**.
3. Запустите на реальном iPhone (симулятор NFC не поддерживает).
