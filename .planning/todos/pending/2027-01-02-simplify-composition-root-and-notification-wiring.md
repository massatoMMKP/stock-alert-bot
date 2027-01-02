---
created: 2027-01-02T00:27:13Z
title: Simplify composition root and notification wiring
area: tooling
files:
  - bin/bot
  - spec/bin/bot_spec.rb
  - lib/infrastructure/notifications/notification_service.rb
---

## Problem

The executable has accumulated responsibilities for assembling dependencies, configuration and presentation. Provider-specific dependency names such as `telegram_provider_class` also make the wiring less neutral when a different notification provider is considered. The user wants this reviewed later, after the current Phase 5 work is integrated, rather than changing the current PR.

## Solution

Evaluate extracting operational event formatting and other presentation responsibilities into small, cohesive collaborators so `bin/bot` remains a readable composition root. Consider generic notification-provider naming or injection where it makes substitution clearer, while retaining the concrete provider selection at the composition boundary. Do not implement WhatsApp integration or assume a provider swap eliminates configuration changes. Preserve existing behavior, JSON events, exit statuses, safe error handling and domain/infrastructure boundaries. Follow incremental RED/GREEN/REFACTOR, run the complete offline suite, and avoid unnecessary abstractions. Reassess the merged code and active phase before planning implementation.
