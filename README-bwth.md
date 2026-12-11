# Test Harness

A playground application for testing and demonstrating various Bitwarden iOS features and flows.

## Overview

The Test Harness app provides a simple interface to trigger and test different scenarios within the Bitwarden iOS ecosystem, including:

- Password Autofill flows
- Passkey registration and sign-in through the Bitwarden SDK (**Register Passkey** and **Use Passkey**)

### Passkey scenarios

The passkey scenarios drive `BitwardenSdk`'s Fido2 authenticator directly. They don't use the OS passkey sheet, a separate Bitwarden app, or a real account:

- A throwaway synthetic identity is created on first use and kept in the Keychain, so its keys survive relaunches.
- Registered passkeys are stored as SDK-encrypted ciphers in `UserDefaults`, under that identity's key.
- **Use Passkey** lists the registered credentials, with cipher ID, user handle and signature-counter details. Tap a credential to sign in with it, or swipe to delete it.

## Purpose

This app is designed for:
- Manual testing of specific flows
- Demonstrating feature functionality
- Debugging and development
- Integration testing scenarios

## Structure

The app follows the same architectural patterns as the main Bitwarden apps:
- Coordinator-based navigation
- Processor/State/Action/Effect pattern for views
- Service container for dependency injection
- Sourcery for mock generation

## Building

The Test Harness is part of the main iOS workspace. To build:

1. Run `./Scripts/bootstrap.sh` to generate the Xcode project
2. Open `Bitwarden.xcworkspace`
3. Select the `TestHarness` scheme
4. Build and run

## Note

This is a development/testing tool and is not intended for production use or App Store distribution.
