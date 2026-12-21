"""Reuse the commissioned footprint and edge algorithms, changing only how they read a pixel."""
from pathlib import Path
s=Path(__file__).resolve().parents[2]/'Sources'
outline=(s/'HandOutlineSampling.swift').read_text()
rim=(s/'StationaryRim.swift').read_text()
outline='enum DirectSampling {\n'+outline[outline.index('    static func sample('):].replace('frame:GrayFrame','frame:BGRA')
rim=rim.replace('StationaryRim','DirectRim').replace('GrayFrame','BGRA').replace('UnsafePointer<UInt8>', 'BGRA')
rim=rim.replace('reference.pixels.count','reference.count').replace('current.pixels.count','current.count')
rim=rim.replace('reference.pixels.withUnsafeBufferPointer { referencePixels in\n            let pixels = referencePixels.baseAddress!', 'reference.read { pixels in')
rim=rim.replace('current.pixels.withUnsafeBufferPointer { buffer in\n            let pixels = buffer.baseAddress!', 'current.read { pixels in')
Path('DirectSampling.swift').write_text('// Generated from Build 374 by make_samples.py\n@testable import PhysicalGoTestRuntime\n'+rim+'\n'+outline)
