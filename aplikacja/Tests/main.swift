import Foundation

var a = FrameAssembler()
let two = FrameAssembler.frame(Data([1, 2, 3])) + FrameAssembler.frame(Data([9]))

var got: [Data] = []
for b in two { got += a.append(Data([b])) }            // bajt po bajcie
precondition(got == [Data([1, 2, 3]), Data([9])])
precondition(a.append(two).count == 2)                 // dwie ramki w jednym kawałku
precondition(a.append(Data([0xFF, 0xFF, 0xFF, 0xFF, 1])).isEmpty)   // absurdalna długość
precondition(a.append(FrameAssembler.frame(Data([7]))) == [Data([7])]) // i powrót do normy
print("ok")
