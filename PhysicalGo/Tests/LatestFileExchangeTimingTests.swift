import Foundation

@main struct LatestFileExchangeTimingTests {
    static func main() {
        func require(_ ok:Bool,_ message:String) {
            if !ok {fputs("FAIL: \(message)\n",stderr);exit(1)}
        }
        let lock=NSLock(),entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
        let writeEntered=DispatchSemaphore(value:0),writeRelease=DispatchSemaphore(value:0)
        var disk=Data("sample173:1795933348.540098:223.78370817750692".utf8)
        var reads=0,blockNext=false,lastRead:Data?
        func replace(_ value:String) {lock.lock();disk=Data(value.utf8);lock.unlock()}
        func wait(_ condition:()->Bool)->Bool {
            for _ in 0..<2000 {if condition() {return true};Thread.sleep(forTimeInterval:0.001)}
            return false
        }
        let read:()->Data? = {
            lock.lock();reads+=1;let value=disk,block=blockNext;blockNext=false;lock.unlock()
            if block {entered.signal();release.wait()}
            lock.lock();lastRead=value;lock.unlock();return value
        }
        let write:(Int)throws->Void = {_ in writeEntered.signal();writeRelease.wait()}
#if BASELINE
        let exchange=LatestFileExchange<Int>(read:read,write:write,completed:{_,_ in})
#else
        let exchange=LatestFileExchange<Int>(pollingInterval:0.1,read:read,write:write,completed:{_,_ in})
#endif
        _=exchange.latest()
        require(wait {exchange.latest() != nil},"initial snapshot arrived")
        // The last priming latest() may have started another baseline read.
        // Wait until that read has captured the OLD payload before replacing
        // host bytes, so an accidentally lucky in-flight read cannot pass.
        require(wait {lock.lock();defer{lock.unlock()};return reads>=2 && lastRead==disk},"priming read captured old host bytes")
        let newer="sample174:1795933348.596739:145.22454096004367"
        replace(newer)
        // Consumer does not call latest at all during the recorded-size pause.
        // The independently owned host status has already advanced.
        Thread.sleep(forTimeInterval:0.85)
        require(exchange.latest()==Data(newer.utf8),
            "first resumed consumer must receive already-acquired newer host status")
#if !BASELINE
        exchange.submit(1)
        require(writeEntered.wait(timeout:.now()+2) == .success,"request writer deliberately blocked")
        replace("new while request writer blocked")
        require(wait {lock.lock();defer{lock.unlock()};return lastRead==disk},"reader advances independently of blocked writer")
        require(exchange.latest()==Data("new while request writer blocked".utf8),"blocked writes cannot age reader cache")
        writeRelease.signal()

        lock.lock();blockNext=true;lock.unlock()
        require(entered.wait(timeout:.now()+2) == .success,"filesystem read deliberately blocked")
        let old=exchange.latest()
        lock.lock();let blockedReads=reads;lock.unlock()
        replace("new while status read blocked")
        Thread.sleep(forTimeInterval:0.85)
        for _ in 0..<1000 {require(exchange.latest()==old,"blocked/global stall cannot renew cached bytes or timestamps")}
        lock.lock();require(reads==blockedReads,"only one reader; no catch-up queue");lock.unlock()
        release.signal()
        require(wait {lock.lock();defer{lock.unlock()};return lastRead==disk},"reader reacquires newest status after IO returns")

        lock.lock();blockNext=true;lock.unlock()
        require(entered.wait(timeout:.now()+2) == .success,"read in flight at stop")
        exchange.stopReading();require(exchange.latest()==nil,"stop clears cached status")
        // Resume while the old filesystem call is still blocked. It must not
        // create a second reader or let that old epoch publish on return.
        replace("new epoch after resume")
        lock.lock();blockNext=true;let beforeResume=reads;lock.unlock()
        exchange.resumeReading();_=exchange.latest();Thread.sleep(forTimeInterval:0.25)
        lock.lock();require(reads==beforeResume,"resume cannot create a competing reader");lock.unlock()
        release.signal()
        require(entered.wait(timeout:.now()+2) == .success,"new-epoch read starts only after old read returns")
        require(exchange.latest()==nil,"old completion is discarded even after resume")
        release.signal()
        require(wait {exchange.latest()==Data("new epoch after resume".utf8)},"resume acquires new evidence")
        exchange.stopReading();Thread.sleep(forTimeInterval:0.25)
        lock.lock();let stoppedReads=reads;lock.unlock()
        Thread.sleep(forTimeInterval:0.25)
        lock.lock();require(reads==stoppedReads,"no zombie polling after stop");lock.unlock()
        require(exchange.latest()==nil,"late completion cannot republish across stop")
        exchange.resumeReading();_=exchange.latest()

        lock.lock();blockNext=true;lock.unlock()
        require(entered.wait(timeout:.now()+2) == .success,"read in flight at close")
        exchange.close();release.signal();Thread.sleep(forTimeInterval:0.25)
        lock.lock();let closedReads=reads;lock.unlock()
        exchange.resumeReading();exchange.submit(2)
        for _ in 0..<1000 {require(exchange.latest()==nil,"close is terminal")}
        Thread.sleep(forTimeInterval:0.25)
        lock.lock();require(reads==closedReads,"no zombie or restarted read after close");lock.unlock()
        require(writeEntered.wait(timeout:.now()+0.05) == .timedOut,"no new write after close")
#endif
        print("PASS continuous acquisition: consumer pause, independent writer, 850ms read stall, stop/resume and close")
    }
}
