import Darwin
import Foundation

/// File-only camera consumers hold a shared flock while they need new images.
/// This probe runs off the control and camera queues. The lock never conveys
/// permission to move or illuminate, and coordination failures leave images on.
enum PausedImageDemand {
    static let filename="paused-image-demand.lock"

    static func hasDemand(at directory:URL)->Bool {
        let parent=Darwin.open(directory.path,O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
        guard parent>=0 else {return true}
        defer {Darwin.close(parent)}
        var directoryInfo=stat(), volumeInfo=statfs()
        let owner=geteuid()
        guard fstat(parent,&directoryInfo)==0,directoryInfo.st_uid==owner,
              directoryInfo.st_mode & 0o022 == 0,
              fstatfs(parent,&volumeInfo)==0,volumeInfo.f_flags & UInt32(MNT_LOCAL) != 0 else {return true}
        let descriptor=openat(parent,filename,O_RDWR | O_CREAT | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK,0o600)
        guard descriptor>=0 else {return true}
        defer {Darwin.close(descriptor)}
        var opened=stat()
        guard fstat(descriptor,&opened)==0,opened.st_uid==owner,opened.st_nlink==1,
              opened.st_mode & mode_t(S_IFMT)==mode_t(S_IFREG),opened.st_mode & 0o7777==0o600 else {return true}
        guard flock(descriptor,LOCK_EX | LOCK_NB)==0 else {return true}
        defer {flock(descriptor,LOCK_UN)}
        var named=stat(),currentDirectory=stat()
        guard fstatat(parent,filename,&named,AT_SYMLINK_NOFOLLOW)==0,
              named.st_dev==opened.st_dev,named.st_ino==opened.st_ino,
              lstat(directory.path,&currentDirectory)==0,
              currentDirectory.st_dev==directoryInfo.st_dev,currentDirectory.st_ino==directoryInfo.st_ino else {return true}
        return false
    }
}
