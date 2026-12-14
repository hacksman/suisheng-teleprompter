import Carbon.HIToolbox

// Register only this shortcut. No keyboard monitoring or Accessibility permission.
@MainActor final class Shortcut {
    private var handler: EventHandlerRef?
    private var key: EventHotKeyRef?
    var action: (() -> Void)?

    func register() -> Bool {
        if key != nil { return true }
        var type = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let status = InstallEventHandler(target, { _,event,ptr in
            guard let event,let ptr else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let result = GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id)
            guard result == noErr,id.signature == 0x43554553,id.id == 1 else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated {
                Unmanaged<Shortcut>.fromOpaque(ptr).takeUnretainedValue().action?()
            }
            return noErr
        },1,&type,Unmanaged.passUnretained(self).toOpaque(),&handler)
        guard status == noErr else { return false }
        let id = EventHotKeyID(signature:0x43554553,id:1)
        if RegisterEventHotKey(UInt32(kVK_Space),UInt32(controlKey | shiftKey),id,target,0,&key) != noErr {
            unregister()
            return false
        }
        return true
    }
    func unregister() {
        if let key { UnregisterEventHotKey(key); self.key = nil }
        if let handler { RemoveEventHandler(handler); self.handler = nil }
    }
}
