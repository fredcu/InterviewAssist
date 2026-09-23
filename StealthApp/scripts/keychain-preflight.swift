#!/usr/bin/env swift
// Non-interactive preflight for the InterviewAssist OpenAI API key Keychain item.
//
// Prints exactly one of KEYCHAIN_READY / KEYCHAIN_MISSING / KEYCHAIN_INTERACTION_REQUIRED /
// KEYCHAIN_ERROR:<OSStatus> and exits with a matching code. Never prints the key itself, and
// never presents authentication UI — safe to run from an unattended automation/CI context
// before attempting a live Realtime test.
//
// Service/account intentionally mirror Config.keychainService/keychainAccount and the query
// shape mirrors KeychainStore.nonInteractiveAvailabilityQuery() — this script has no access to
// the app's Swift module (it isn't run through the Xcode build), so the few lines below are
// kept in sync by hand rather than shared.
//
// Usage: swift StealthApp/scripts/keychain-preflight.swift

import Foundation
import LocalAuthentication
import Security

let service = "com.stealth.app"
let account = "openai-api-key"

let context = LAContext()
context.interactionNotAllowed = true
let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: service,
    kSecAttrAccount as String: account,
    kSecReturnData as String: false,
    kSecUseAuthenticationContext as String: context,
]

var result: AnyObject?
let status = SecItemCopyMatching(query as CFDictionary, &result)

switch status {
case errSecSuccess:
    print("KEYCHAIN_READY")
    exit(0)
case errSecItemNotFound:
    print("KEYCHAIN_MISSING")
    exit(1)
case errSecInteractionNotAllowed, errSecAuthFailed:
    print("KEYCHAIN_INTERACTION_REQUIRED")
    exit(2)
default:
    print("KEYCHAIN_ERROR:\(status)")
    exit(3)
}
