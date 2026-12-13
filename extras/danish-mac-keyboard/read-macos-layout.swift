import Carbon
import Foundation
let filter = [kTISPropertyInputSourceID as String: "com.apple.keylayout.Danish"] as CFDictionary
guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource], let src = list.first else { print("no Danish layout"); exit(1) }
let ptr = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData)!
let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
let names: [(String, UInt16)] = [("TLDE",10),("LSGT",50),("AE01",18),("AE02",19),("AE03",20),("AE04",21),("AE05",23),("AE06",22),("AE07",26),("AE08",28),("AE09",25),("AE10",29),("AE11",27),("AE12",24),
 ("AD01",12),("AD02",13),("AD03",14),("AD04",15),("AD05",17),("AD06",16),("AD07",32),("AD08",34),("AD09",31),("AD10",35),("AD11",33),("AD12",30),
 ("AC01",0),("AC02",1),("AC03",2),("AC04",3),("AC05",5),("AC06",4),("AC07",38),("AC08",40),("AC09",37),("AC10",41),("AC11",39),("BKSL",42),
 ("AB01",6),("AB02",7),("AB03",8),("AB04",9),("AB05",11),("AB06",45),("AB07",46),("AB08",43),("AB09",47),("AB10",44),("SPCE",49)]
// modifier state for UCKeyTranslate is (EventModifiers >> 8) & 0xFF: shift=0x02, option=0x08
let mods: [UInt32] = [0, 0x02, 0x08, 0x0A]
var out: [[String: Any]] = []
data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
  let layout = raw.baseAddress!.assumingMemoryBound(to: UCKeyboardLayout.self)
  for (name, code) in names {
    var levels: [[String: Any]] = []
    for m in mods {
      var dead: UInt32 = 0
      var len = 0
      var chars = [UniChar](repeating: 0, count: 8)
      UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), m, UInt32(LMGetKbdType()), 0, &dead, 8, &len, &chars)
      var s = String(utf16CodeUnits: chars, count: len)
      var isDead = false
      if dead != 0 { // a dead key: press space after it to see the accent it stands for
        isDead = true
        UCKeyTranslate(layout, 49, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), 0, &dead, 8, &len, &chars)
        s = String(utf16CodeUnits: chars, count: len)
      }
      levels.append(["char": s, "dead": isDead])
    }
    out.append(["key": name, "maccode": code, "levels": levels])
  }
}
let json = try! JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
FileManager.default.createFile(atPath: "danish-mac.json", contents: json)
print("wrote \(out.count) keys; keyboard type \(LMGetKbdType())")
