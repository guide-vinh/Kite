@testable import CoreKit
import Testing

/// `ProjectPathRules.isSensitive`: the one rule both content searchers use to never read secrets (NFR-SEC-03).
struct SensitivePathRuleTests {
    @Test(arguments: [
        ".env", ".env.local", ".env.production", "prod.env", "config/.env", "a/b/.ENV.Local", "Staging.ENV",
        ".ssh/id_ed25519", "home/.ssh/config", ".SSH/known_hosts", ".ssh",
        "login.keychain", "Library/Keychains/login.keychain-db", "x/Login.KEYCHAIN-DB",
        "/Users/someone/.ssh/id_rsa", ".env/lib/site.py",
    ])
    func secretsAreSensitive(_ path: String) {
        #expect(ProjectPathRules.isSensitive(path))
    }

    @Test(arguments: [
        "env", "src/environment.swift", "a.envrc", ".envrc", "docs/env.md", "ssh/config", "my.ssh.txt", ".sshrc",
        "keychain.swift", "Keychain/Readme.md", "a.keychain.bak", "", "src/.gitignore",
    ])
    func ordinaryPathsAreNotSensitive(_ path: String) {
        #expect(!ProjectPathRules.isSensitive(path))
    }
}
