# AMap integration

`AmapProvider` keeps the server key in runtime secrets only. The HTTP adapter
uses a four-second timeout, failure threshold and temporary circuit suspension.
Production adds metrics and an approved cache. Imports must be idempotent by
AMap ID and duplicate-checked by normalized name, phone and coordinates.
Human-verified fields are never overwritten automatically. Client keys remain
platform/domain restricted and are unrelated to the server key.
