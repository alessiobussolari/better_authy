# BetterAuth - Features & Architecture

## Overview

BetterAuth is a modern, passwordless-first authentication solution for Ruby on Rails applications. It provides a secure, developer-friendly approach to user authentication with built-in support for magic links, TOTP/HOTP, device recognition, and comprehensive security features.

### Core Philosophy

- **Passwordless First**: No password storage, reducing security risks
- **Multi-Factor Ready**: TOTP/HOTP support with recovery codes
- **Device Intelligence**: Smart device recognition with remember-me functionality
- **Security by Default**: Rate limiting, encryption, and audit logging built-in
- **Rails-Native**: Follows Rails conventions and integrates seamlessly

---

## Model & Table Name Customization

BetterAuth allows you to **fully customize model and table names** during installation. Instead of being forced to use `User` and `Team`, you can use any names that fit your domain: `Admin`, `Account`, `Member`, `Organization`, `Workspace`, `Company`, etc.

### Philosophy

**Convention with Flexibility**: BetterAuth defaults to Rails conventions (`User` → `users` table), but allows complete customization when your domain requires different naming.

**All Models are Configurable**: Not just the main authenticatable model, but ALL BetterAuth models can be renamed:
- Primary: `User` → `Admin`, `Account`, `Member`, etc.
- Multi-tenancy: `Organization` (default) → `Team`, `Workspace`, `Company`, etc.
- Sessions: `Session` → `AdminSession`, `UserSession`, etc.
- Devices: `DeviceFingerprint` → `AdminDevice`, `TrustedDevice`, etc.
- And all 15+ other BetterAuth models

### Installation with Custom Names

**Basic Syntax**:
```bash
# Default installation (User + Organization)
rails g better_auth:install

# Custom primary model (Organization remains default)
rails g better_auth:install Admin

# Custom primary + multi-tenancy models
rails g better_auth:install Admin Organization  # Same as default for second arg
rails g better_auth:install User Team           # Use Team instead of Organization
rails g better_auth:install Account Workspace   # Custom names for both

# All models custom (advanced)
rails g better_auth:install Admin Organization \
  --session=AdminSession \
  --device=AdminDevice \
  --passwordless=AdminChallenge \
  --otp=AdminOtp \
  --oauth=AdminOAuthIdentity \
  --webauthn=AdminCredential
```

**What Happens During Installation**:
1. Generator creates `config/initializers/better_auth.rb`
2. All model names are stored in the initializer (read-only after generation)
3. Subsequent generators (`rails g better_auth:migrations`, etc.) read these names
4. All migrations, models, controllers, routes use the configured names

### Common Use Cases

#### Use Case 1: Admin-Only Authentication

```bash
rails g better_auth:install Admin
rails g better_auth:migrations
rails db:migrate
```

**Generated Tables**:
- `admins` (instead of `users`)
- `admin_passwordless_challenges` (instead of `passwordless_challenges`)
- `admin_otp_settings`
- `admin_otp_recovery_codes`
- `admin_device_fingerprints`
- `admin_rate_limit_logs`

**Models Created**:
```ruby
class Admin < ApplicationRecord
  include BetterAuth::Authenticatable
end

class AdminPasswordlessChallenge < ApplicationRecord
  belongs_to :admin, class_name: 'Admin', foreign_key: 'admin_id'
end

class AdminOtpSetting < ApplicationRecord
  belongs_to :admin, class_name: 'Admin', foreign_key: 'admin_id'
end
```

**Routes Generated**:
```ruby
# config/routes.rb
namespace :auth do
  namespace :admins do
    post 'passwordless/request'  # Request magic link
    get 'passwordless/verify'     # Verify token
    post 'otp/verify'             # Verify TOTP code
  end
end
```

**Helpers Available**:
```ruby
current_admin          # Returns signed-in Admin instance
admin_signed_in?       # Returns true if admin authenticated
authenticate_admin!    # Before action to require authentication
```

#### Use Case 2: Multi-Tenancy with Organizations (Default)

```bash
# Using default Organization for multi-tenancy
rails g better_auth:install User  # Organization is default for second arg
rails g better_auth:migrations
rails g better_auth:add_teams  # Creates organizations, organization_members, organization_invitations
rails db:migrate

# Or with custom Account model
rails g better_auth:install Account Organization
rails g better_auth:migrations
rails g better_auth:add_teams
rails db:migrate
```

**Generated Tables**:
- `accounts` (primary authenticatable)
- `organizations` (instead of `teams`)
- `organization_members` (join table)
- `organization_invitations`
- `account_passwordless_challenges`
- `account_sessions`

**Models Created**:
```ruby
class Account < ApplicationRecord
  include BetterAuth::Authenticatable
  has_many :organization_memberships,
           class_name: 'OrganizationMember',
           foreign_key: 'account_id'
  has_many :organizations, through: :organization_memberships
end

class Organization < ApplicationRecord
  has_many :organization_members, foreign_key: 'organization_id'
  has_many :accounts, through: :organization_members
end

class OrganizationMember < ApplicationRecord
  belongs_to :account, class_name: 'Account', foreign_key: 'account_id'
  belongs_to :organization, class_name: 'Organization', foreign_key: 'organization_id'
end
```

#### Use Case 3: Using Team Instead of Organization

```bash
# Override default Organization with Team
rails g better_auth:install User Team
rails g better_auth:migrations
rails g better_auth:add_teams
rails db:migrate
```

**Generated Tables**:
- `users` (primary authenticatable)
- `teams` (instead of default `organizations`)
- `team_members` (instead of `organization_members`)
- `team_invitations` (instead of `organization_invitations`)

**Models Created**:
```ruby
class User < ApplicationRecord
  include BetterAuth::Authenticatable
  has_many :team_memberships, class_name: 'TeamMember', foreign_key: 'user_id'
  has_many :teams, through: :team_memberships
end

class Team < ApplicationRecord
  has_many :team_members, foreign_key: 'team_id'
  has_many :users, through: :team_members
end
```

#### Use Case 4: Hybrid Multi-Model Setup

```bash
# First, install Member authentication
rails g better_auth:install Member Company
rails g better_auth:migrations
rails db:migrate

# Later, add separate Admin authentication (different namespace)
rails g better_auth:install Admin --namespace=admin_auth
rails g better_auth:migrations --namespace=admin_auth
rails db:migrate
```

**Result**: Two completely separate authentication systems in the same app:
- `members` table → public-facing users
- `admins` table → internal staff
- Separate routes: `/auth/members/...` vs `/admin_auth/admins/...`
- Separate sessions, devices, rate limits

### Table Naming Convention

**Default Behavior** (when model is `Admin`):

| Model Class | Table Name | Foreign Key |
|-------------|------------|-------------|
| `Admin` | `admins` | `admin_id` |
| `AdminPasswordlessChallenge` | `admin_passwordless_challenges` | `admin_id` |
| `AdminSession` | `admin_sessions` | `admin_id` |
| `AdminDeviceFingerprint` | `admin_device_fingerprints` | `admin_id` |
| `AdminOtpSetting` | `admin_otp_settings` | `admin_id` |
| `AdminOtpRecoveryCode` | `admin_otp_recovery_codes` | `admin_id` |
| `AdminOAuthIdentity` | `admin_oauth_identities` | `admin_id` |
| `AdminWebAuthnCredential` | `admin_webauthn_credentials` | `admin_id` |
| `Organization` | `organizations` | `organization_id` |
| `OrganizationMember` | `organization_members` | `account_id`, `organization_id` |
| `OrganizationInvitation` | `organization_invitations` | `organization_id` |
| `AdminAuditLog` | `admin_audit_logs` | `admin_id` |
| `AdminRateLimitLog` | `admin_rate_limit_logs` | N/A |
| `AdminWebhookEndpoint` | `admin_webhook_endpoints` | N/A |
| `AdminWebhookDelivery` | `admin_webhook_deliveries` | `admin_webhook_endpoint_id` |
| `AdminNotification` | `admin_notifications` | `admin_id` |

**Rails Standard Pluralization**: BetterAuth follows Rails naming conventions (`Admin` → `admins`, `AdminOtpSetting` → `admin_otp_settings`).

### All Configurable Models (15 Total)

When you run `rails g better_auth:install Admin` (Organization is default), **all 15 models** are automatically renamed:

| Default Model | Custom Model (Admin/Organization) | Purpose |
|---------------|-----------------------------------|---------|
| `User` | `Admin` | Primary authenticatable entity |
| `PasswordlessChallenge` | `AdminPasswordlessChallenge` | Magic link/SMS tokens |
| `OtpSetting` | `AdminOtpSetting` | TOTP/HOTP configuration |
| `OtpRecoveryCode` | `AdminOtpRecoveryCode` | 2FA backup codes |
| `DeviceFingerprint` | `AdminDeviceFingerprint` | Device recognition + remember me |
| `Session` | `AdminSession` | Multi-device session tracking |
| `OAuthIdentity` | `AdminOAuthIdentity` | Social login connections |
| `WebAuthnCredential` | `AdminWebAuthnCredential` | Passkey/biometric credentials |
| `Organization` (default) | `Organization` (or `Team`, `Company`, `Workspace`) | Multi-tenancy container |
| `OrganizationMember` (default) | `OrganizationMember` (or `TeamMember`) | User-to-organization membership |
| `OrganizationInvitation` (default) | `OrganizationInvitation` (or `TeamInvitation`) | Pending invites |
| `AuditLog` | `AdminAuditLog` | Security event tracking |
| `RateLimitLog` | `AdminRateLimitLog` | Anti-brute force tracking |
| `WebhookEndpoint` | `AdminWebhookEndpoint` | Webhook subscriptions |
| `WebhookDelivery` | `AdminWebhookDelivery` | Webhook delivery logs |
| `Notification` | `AdminNotification` | In-app notifications |

### Foreign Key Strategy

**Dynamic Foreign Keys**: All associations use the configured model name to generate foreign keys.

**Example** (when primary model is `Admin`):

```ruby
# AdminPasswordlessChallenge model
class AdminPasswordlessChallenge < ApplicationRecord
  belongs_to :admin, class_name: 'Admin', foreign_key: 'admin_id'
end

# Migration for admin_passwordless_challenges table
create_table :admin_passwordless_challenges do |t|
  t.references :admin, null: false, foreign_key: { to_table: :admins }
  t.string :token_digest, null: false
  t.datetime :expires_at, null: false
  # ...
end
```

**Multi-Model Associations** (when using `Admin` + `Organization`):

```ruby
# OrganizationMember model (join table)
class OrganizationMember < ApplicationRecord
  belongs_to :admin, class_name: 'Admin', foreign_key: 'admin_id'
  belongs_to :organization, class_name: 'Organization', foreign_key: 'organization_id'

  enum role: { member: 0, admin: 1, owner: 2 }
end

# Migration
create_table :organization_members do |t|
  t.references :admin, null: false, foreign_key: { to_table: :admins }
  t.references :organization, null: false, foreign_key: { to_table: :organizations }
  t.integer :role, null: false, default: 0
  # ...
end
```

### Configuration Reference

After running `rails g better_auth:install Admin` (Organization is default for second argument), the initializer contains:

```ruby
# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  # Model Names (READ-ONLY - set during installation)
  # To change these, run: rails g better_auth:uninstall && rails g better_auth:install NewModel

  config.user_class_name = 'Admin'
  config.organization_class_name = 'Organization'  # Default multi-tenancy model

  # Derived model names (automatically generated from user_class_name)
  config.session_class_name = 'AdminSession'
  config.device_class_name = 'AdminDeviceFingerprint'
  config.passwordless_class_name = 'AdminPasswordlessChallenge'
  config.otp_setting_class_name = 'AdminOtpSetting'
  config.otp_recovery_code_class_name = 'AdminOtpRecoveryCode'
  config.oauth_identity_class_name = 'AdminOAuthIdentity'
  config.webauthn_credential_class_name = 'AdminWebAuthnCredential'

  # Derived from organization_class_name
  config.organization_member_class_name = 'OrganizationMember'
  config.organization_invitation_class_name = 'OrganizationInvitation'

  # Other derived models
  config.audit_log_class_name = 'AdminAuditLog'
  config.rate_limit_log_class_name = 'AdminRateLimitLog'
  config.webhook_endpoint_class_name = 'AdminWebhookEndpoint'
  config.webhook_delivery_class_name = 'AdminWebhookDelivery'
  config.notification_class_name = 'AdminNotification'

  # ... rest of configuration (features, rate limits, etc.)
end
```

**Note**: If you prefer `Team` instead of `Organization`, install with:
```bash
rails g better_auth:install Admin Team
# This sets config.organization_class_name = 'Team' (internal config key stays 'organization')
```

**Important Notes**:
- Model names are **read-only** after installation
- To change model names, run `rails g better_auth:uninstall` then reinstall
- Changing model names manually in the initializer will break the gem
- All subsequent generators read these names from the initializer

### Migration Examples with Custom Names

#### Example 1: Basic Admin Setup

**Command**:
```bash
rails g better_auth:install Admin
rails g better_auth:migrations
```

**Generated Migration** (`db/migrate/xxx_create_better_auth_admins.rb`):
```ruby
class CreateBetterAuthAdmins < ActiveRecord::Migration[7.0]
  def change
    create_table :admins do |t|
      t.string :email, null: false
      t.datetime :suspended_at
      t.string :suspended_reason
      t.bigint :suspended_by_id  # FK to admins table (self-referential)
      t.datetime :last_sign_in_at
      t.string :last_sign_in_ip
      t.datetime :current_sign_in_at
      t.string :current_sign_in_ip
      t.integer :sign_in_count, default: 0, null: false
      t.integer :failed_attempts, default: 0, null: false
      t.datetime :locked_at
      t.timestamps
    end

    add_index :admins, :email, unique: true
    add_index :admins, :suspended_at
    add_index :admins, :suspended_by_id
    add_index :admins, :locked_at
    add_index :admins, :last_sign_in_at

    add_foreign_key :admins, :admins, column: :suspended_by_id
  end
end
```

**Generated Migration** (`db/migrate/xxx_create_better_auth_admin_passwordless_challenges.rb`):
```ruby
class CreateBetterAuthAdminPasswordlessChallenges < ActiveRecord::Migration[7.0]
  def change
    create_table :admin_passwordless_challenges do |t|
      t.references :admin, null: false, foreign_key: { to_table: :admins }
      t.string :delivery_method, null: false  # 'email' or 'sms'
      t.string :token_digest, null: false     # HMAC-SHA256 hashed token
      t.datetime :expires_at, null: false
      t.datetime :verified_at
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end

    add_index :admin_passwordless_challenges, :token_digest, unique: true
    add_index :admin_passwordless_challenges, :expires_at
    add_index :admin_passwordless_challenges, [:admin_id, :verified_at]
  end
end
```

#### Example 2: Account + Organization Multi-Tenancy

**Command**:
```bash
rails g better_auth:install Account Organization
rails g better_auth:migrations
rails g better_auth:add_teams
```

**Generated Migration** (`db/migrate/xxx_create_better_auth_organizations.rb`):
```ruby
class CreateBetterAuthOrganizations < ActiveRecord::Migration[7.0]
  def change
    create_table :organizations do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.text :description
      t.string :logo_url
      t.jsonb :settings, default: {}, null: false
      t.timestamps
    end

    add_index :organizations, :slug, unique: true
    add_index :organizations, :name
  end
end
```

**Generated Migration** (`db/migrate/xxx_create_better_auth_organization_members.rb`):
```ruby
class CreateBetterAuthOrganizationMembers < ActiveRecord::Migration[7.0]
  def change
    create_table :organization_members do |t|
      t.references :account, null: false, foreign_key: { to_table: :accounts }
      t.references :organization, null: false, foreign_key: { to_table: :organizations }
      t.integer :role, null: false, default: 0  # 0: member, 1: admin, 2: owner
      t.datetime :joined_at, null: false, default: -> { 'CURRENT_TIMESTAMP' }
      t.timestamps
    end

    add_index :organization_members, [:account_id, :organization_id], unique: true, name: 'index_org_members_on_account_and_org'
    add_index :organization_members, :role
  end
end
```

### Generator Behavior with Custom Names

**All feature generators respect the configured model names**:

```bash
# After installing as Admin
rails g better_auth:install Admin
rails g better_auth:migrations

# Add password support → adds password_digest to admins table
rails g better_auth:add_password
# Migration: add_column :admins, :password_digest, :string

# Add sessions → creates admin_sessions table
rails g better_auth:add_sessions
# Migration: create_table :admin_sessions with admin_id foreign key

# Add OAuth → creates admin_oauth_identities table
rails g better_auth:add_oauth
# Migration: create_table :admin_oauth_identities with admin_id foreign key

# Add WebAuthn → creates admin_webauthn_credentials table
rails g better_auth:add_webauthn
# Migration: create_table :admin_webauthn_credentials with admin_id foreign key

# Add audit logging → creates admin_audit_logs table
rails g better_auth:add_audit_log
# Migration: create_table :admin_audit_logs with admin_id foreign key
```

**View generators also respect custom names**:

```bash
# After installing as Admin
rails g better_auth:views:core
# Generates: app/views/auth/admins/new.html.erb
#            app/views/auth/admins/passwordless/new.html.erb

rails g better_auth:views:otp
# Generates: app/views/auth/admins/otp/new.html.erb
#            app/views/auth/admins/otp/setup.html.erb
```

### Best Practices

#### ✅ DO:
- Use singular model names (`Admin`, not `Admins`)
- Follow Rails naming conventions (`Admin` → `admins` table)
- Use descriptive, domain-specific names (`Member`, `Subscriber`, `Participant`)
- Prefix related models consistently (`Admin` → `AdminSession`, `AdminDevice`)
- Test generator output before running migrations

#### ❌ DON'T:
- Don't use plural model names (`Admins` - will create `adminses` table)
- Don't mix naming styles (`User` + `admin_session` - inconsistent)
- Don't change model names in initializer after installation (will break associations)
- Don't use reserved Ruby/Rails keywords (`Class`, `Module`, `Object`)
- Don't use names that conflict with existing models

#### Migration from Default Naming

If you already have a `users` table and want to rename to `admins`:

```bash
# Option 1: Manual migration
rails g migration RenameUsersToBetterAuthAdmins
# Write custom migration to rename table + update foreign keys

# Option 2: Fresh install with custom names
rails g better_auth:uninstall  # Removes initializer
rails g better_auth:install Admin
rails g better_auth:migrations
# Review migrations, then run db:migrate
```

### Troubleshooting

**Problem**: Generator still creates `users` table despite custom name
```bash
# Solution: Check initializer was created
cat config/initializers/better_auth.rb | grep user_class_name
# If missing, re-run: rails g better_auth:install Admin
```

**Problem**: Foreign keys still use `user_id`
```bash
# Solution: Ensure you ran migrations AFTER setting custom names
rails db:migrate:status  # Check migration order
# Migrations generated BEFORE custom install will use default names
```

**Problem**: Routes still use `/auth/users/...`
```bash
# Solution: Restart server after changing initializer
# Routes are generated from config at boot time
```

**Problem**: Associations not working (`admin.sessions` returns nil)
```bash
# Solution: Check model includes BetterAuth::Authenticatable
# app/models/admin.rb
class Admin < ApplicationRecord
  include BetterAuth::Authenticatable  # This generates associations
end
```

---

## Database Schema

### Migration Strategy

BetterAuth uses a **config-first, modular migration approach**:

**Philosophy**: Generate initializer first, review config, then create only the migrations you need.

#### Installation Flow

```
1. rails g better_auth:install [USER_MODEL] [ORGANIZATION_MODEL]
   ↓
   Creates initializer ONLY (no migrations)
   Optional: Specify custom model names (e.g., Admin, Team)
   Defaults: User Organization (if no arguments provided)

2. Edit config/initializers/better_auth.rb
   ↓
   Review all options, decide which features to enable
   Model names are read-only (set during step 1)

3. rails g better_auth:migrations
   ↓
   Generates base migrations (6 core tables)
   Uses model names from initializer (e.g., admins, admin_passwordless_challenges)

4. rails db:migrate
   ↓
   Creates base schema with custom table names

5. (Optional) Enable additional features
   ↓
   - rails g better_auth:add_sms → adds sms_number column to custom table (e.g., admins)
   - rails g better_auth:add_audit_log → creates audit_logs table (e.g., admin_audit_logs)
```

**Custom Naming Examples**:
```bash
# Default (User + Organization)
rails g better_auth:install

# Custom primary model (Organization remains default)
rails g better_auth:install Admin

# Custom primary + organization models
rails g better_auth:install Account Organization  # Explicit, same as default
rails g better_auth:install User Team             # Override to use Team instead

# All subsequent generators respect these names
rails g better_auth:migrations        # Creates admins, admin_passwordless_challenges, etc.
rails g better_auth:add_sessions       # Creates admin_sessions table
rails g better_auth:add_teams          # Creates organizations, organization_members tables (or teams, team_members if Team configured)
```

#### Core Tables (Always Created)

**Base migrations** (via `rails g better_auth:migrations`):
1. `users` - Email-only passwordless (no `sms_number` initially)
2. `passwordless_challenges` - Magic links/SMS tokens
3. `otp_settings` - TOTP/HOTP configuration
4. `otp_recovery_codes` - Backup codes
5. `device_fingerprints` - Device recognition + remember me
6. `rate_limit_logs` - Anti-brute force

**Note**: If you installed with custom model names (e.g., `rails g better_auth:install Admin`), table names will be:
1. `admins` (instead of `users`)
2. `admin_passwordless_challenges`
3. `admin_otp_settings`
4. `admin_otp_recovery_codes`
5. `admin_device_fingerprints`
6. `admin_rate_limit_logs`

#### Optional Features (Feature Generators)

**SMS passwordless** (via `rails g better_auth:add_sms`):
- Adds `sms_number` column to existing `users` table

**Password authentication** (via `rails g better_auth:add_password`):
- Adds `password_digest` column to existing `users` table
- Enables hybrid passwordless + password mode

**Session management** (via `rails g better_auth:add_sessions`):
- Creates `sessions` table for multi-device tracking
- Enables session listing, revocation, "logout everywhere"

**Email confirmation** (via `rails g better_auth:add_email_confirmation`):
- Adds email verification columns to `users` table
- Email ownership validation before account activation

**OAuth/Social login** (via `rails g better_auth:add_oauth`):
- Creates `oauth_identities` table
- Supports Google, GitHub, Apple, Microsoft providers

**WebAuthn/Passkeys** (via `rails g better_auth:add_webauthn`):
- Creates `webauthn_credentials` table
- Biometric auth (Face ID, Touch ID, YubiKey)

**Teams/Organizations** (via `rails g better_auth:add_teams`):
- Creates `teams`, `team_members`, `team_invitations` tables
- Multi-tenancy with role-based access

**Audit logging** (via `rails g better_auth:add_audit_log`):
- Creates `audit_logs` table for security event tracking

**Admin dashboard** (mountable engine):
- No migration required
- Enable via `config.admin_enabled = true`
- Mount at custom path (default: `/admin/auth`)

#### Progressive Enhancement Examples

**Scenario 1: Start with email only, add SMS later**

```bash
# Initial install
rails g better_auth:install
# config.sms_passwordless = false (default)

rails g better_auth:migrations
rails db:migrate

# 3 months later... need SMS support
# 1. Update initializer
# config.sms_passwordless = true

# 2. Generate migration
rails g better_auth:add_sms

# 3. Apply migration
rails db:migrate
```

**Scenario 2: Enable audit logging for compliance**

```bash
# Initially disabled
# config.audit_log_enabled = false (default)

# Later, compliance requirement
# 1. Update initializer
# config.audit_log_enabled = true

# 2. Generate table
rails g better_auth:add_audit_log

# 3. Apply migration
rails db:migrate
```

**Scenario 3: Add password support for hybrid authentication**

```bash
# Initial install (passwordless only)
rails g better_auth:install
rails g better_auth:migrations
rails db:migrate

# Later, need to support traditional password login too
# 1. Update initializer
# config.password_enabled = true

# 2. Generate migration
rails g better_auth:add_password

# 3. Apply migration
rails db:migrate
```

**Migration Preview**:
```ruby
class AddPasswordToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    add_column :users, :password_digest, :string
  end
end
```

**Scenario 4: Full hybrid install from start**

```bash
# 1. Generate initializer
rails g better_auth:install

# 2. Enable all features
# config.password_enabled = true
# config.sms_passwordless = true
# config.audit_log_enabled = true

# 3. Generate all migrations at once
rails g better_auth:migrations
rails g better_auth:add_password
rails g better_auth:add_sms
rails g better_auth:add_audit_log

# 4. Apply all
rails db:migrate
```

---

### 1. `users` (Base Table)

**Purpose**: Core user identity for passwordless authentication

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes the `admins` table. All foreign keys to this table become `admin_id` (e.g., `suspended_by_id` becomes FK to `admins` table).

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `email` | string | NOT NULL, UNIQUE | Primary identifier |
| `suspended_at` | datetime | NULL | When account was suspended |
| `suspended_reason` | string | NULL | Reason for suspension |
| `suspended_by_id` | bigint | NULL, FK → users | Admin who suspended |
| `last_sign_in_at` | datetime | NULL | Last successful login |
| `last_sign_in_ip` | string | NULL | IP of last login |
| `current_sign_in_at` | datetime | NULL | Current session login time |
| `current_sign_in_ip` | string | NULL | Current session IP |
| `sign_in_count` | integer | DEFAULT 0 | Total number of logins |
| `failed_attempts` | integer | DEFAULT 0 | Failed login attempts counter |
| `locked_at` | datetime | NULL | When account was locked (too many failures) |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Design Decision**:
- Passwordless-first approach by default
- No `password_digest` or `sms_number` in base table
- Both are opt-in features via separate migrations

**Indexes**:
- `index_users_on_email` (unique)
- `index_users_on_suspended_at` (for filtering active/suspended users)
- `index_users_on_suspended_by_id` (for admin action queries)
- `index_users_on_locked_at` (for filtering locked accounts)
- `index_users_on_last_sign_in_at` (for user activity reports)
- `index_users_on_unconfirmed_email` (unique, partial: `WHERE unconfirmed_email IS NOT NULL`)

**Optional Columns** (via feature migrations):
- `sms_number` (string, NULL) - Added by `rails g better_auth:add_sms`
- `password_digest` (string, NULL) - Added by `rails g better_auth:add_password`
- `email_verified_at` (datetime, NULL) - Added by `rails g better_auth:add_email_confirmation`
- `unconfirmed_email` (string, NULL) - For pending email changes
- `confirmation_token` (string, NULL) - Hashed confirmation token
- `confirmation_sent_at` (datetime, NULL) - When confirmation email sent

**Authentication Modes**:
1. **Passwordless Only** (default): Email magic links only
2. **Passwordless + SMS**: Add `sms_number` column
3. **Passwordless + Password**: Add `password_digest` column (hybrid mode)
4. **Full Hybrid**: All three methods enabled (passwordless email, SMS, password)

**Email Verification** (optional):
- Require email confirmation before account activation
- Prevents fake/disposable email registration
- Email change requires new email confirmation

**Account Status & Security**:

```ruby
# Account suspension (admin action)
user.suspend!(reason: "Terms of Service violation")
user.suspended?  # => true
user.unsuspend!

# Account locking (automatic after failed attempts)
user.lock_access!(reason: "Too many failed attempts")
user.locked?  # => true
user.unlock_access!

# Scopes for querying
User.active          # Not suspended, not locked
User.suspended       # Currently suspended
User.locked          # Currently locked
User.inactive        # Suspended OR locked

# Activity tracking
user.last_sign_in_at          # Last login time
user.last_sign_in_ip          # Last login IP
user.sign_in_count            # Total logins
user.update_tracked_fields!(request)  # Updates tracking on login
```

**Failed Login Protection**:
- `failed_attempts` counter incremented on wrong password/OTP
- After N failed attempts (configurable, default: 5), account is locked
- `locked_at` timestamp records when lock occurred
- Automatic unlock after TTL (configurable, default: 1 hour) or manual unlock

**Example: Failed Login Flow**:
```ruby
# In authentication service
def verify_credentials(user, password)
  if user.locked?
    raise BetterAuth::AccountLocked, "Account locked until #{user.locked_until}"
  end

  if user.suspended?
    raise BetterAuth::AccountSuspended, user.suspended_reason
  end

  unless user.authenticate(password)
    user.increment_failed_attempts!
    # Auto-lock if threshold exceeded
    user.lock_access! if user.failed_attempts >= BetterAuth.config.max_failed_attempts
    raise BetterAuth::InvalidCredentials
  end

  # Reset on successful login
  user.reset_failed_attempts!
  user.update_tracked_fields!(request)
end
```

**Configuration**:
```ruby
config.max_failed_attempts = 5
config.lock_duration = 1.hour
config.unlock_strategy = :time  # or :email or :both
config.track_sign_in = true  # Track last_sign_in_at, IP, count
```

---

### 2. `passwordless_challenges` (Magic Links & SMS)

**Purpose**: Temporary tokens for email/SMS authentication flows

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_passwordless_challenges` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NOT NULL, FK → users | |
| `token` | string | NOT NULL, UNIQUE | UUID v4, hashed in DB |
| `delivery_method` | enum | NOT NULL | `:email` or `:sms` |
| `verified_at` | datetime | NULL | Timestamp when used |
| `attempts` | integer | DEFAULT 0 | Rate limiting counter |
| `expires_at` | datetime | NOT NULL | Configurable TTL |
| `created_at` | datetime | NOT NULL | |

**Indexes**:
- `index_passwordless_challenges_on_user_id`
- `index_passwordless_challenges_on_token` (unique)
- `index_passwordless_challenges_on_expires_at` (for cleanup queries)
- `index_passwordless_challenges_on_verified_at` (for active challenge queries)

**Token Strategy**: UUID v4 for balance between security and debuggability

**Cleanup**: Automatic deletion of expired/verified challenges via background job

**Background Job Example**:
```ruby
# app/jobs/better_auth/cleanup_passwordless_challenges_job.rb
module BetterAuth
  class CleanupPasswordlessChallengesJob < ApplicationJob
    queue_as :default

    def perform
      # Delete expired challenges
      expired = PasswordlessChallenge.where('expires_at < ?', Time.current).delete_all

      # Delete verified challenges older than 24 hours (keep for audit trail)
      verified = PasswordlessChallenge.where.not(verified_at: nil)
                                      .where('verified_at < ?', 24.hours.ago)
                                      .delete_all

      Rails.logger.info("BetterAuth: Cleaned up #{expired} expired and #{verified} old verified challenges")
    end
  end
end

# Run hourly via cron
# CleanupPasswordlessChallengesJob.perform_later
```

---

### 3. `otp_settings` (TOTP/HOTP Configuration)

**Purpose**: Per-user OTP configuration and encrypted secret storage

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_otp_settings` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NOT NULL, UNIQUE, FK → users | One OTP config per user |
| `secret` | string | NOT NULL | Encrypted TOTP/HOTP seed |
| `otp_type` | enum | NOT NULL | `:totp` or `:hotp` |
| `enabled_at` | datetime | NULL | When activated |
| `backup_codes_generated_at` | datetime | NULL | Last generation time |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Indexes**:
- `index_otp_settings_on_user_id` (unique)

**Security**: `secret` encrypted using Rails credentials or custom encryption key

---

### 4. `otp_recovery_codes` (Backup Codes)

**Purpose**: Single-use recovery codes for TOTP/HOTP access recovery

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_otp_recovery_codes` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `otp_settings_id` | bigint | NOT NULL, FK → otp_settings | |
| `code` | string | NOT NULL | Hashed (bcrypt) |
| `used_at` | datetime | NULL | Timestamp when consumed |
| `created_at` | datetime | NOT NULL | |

**Indexes**:
- `index_otp_recovery_codes_on_otp_settings_id`
- `index_otp_recovery_codes_on_used_at`

**Lifecycle**: 9 codes generated per user, deleted after use, regeneratable

---

### 5. `device_fingerprints` (Device Tracking + Remember Me)

**Purpose**: Smart device recognition and long-lived session management

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_device_fingerprints` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NOT NULL, FK → users | |
| `fingerprint_hash` | string | NOT NULL | Multi-layer hash (see below) |
| `device_name` | string | NULL | User-friendly name (e.g., "Chrome on macOS") |
| `remember_token` | string | NULL | HMAC-SHA256 hashed long-lived token |
| `remember_token_expires_at` | datetime | NULL | Configurable expiry |
| `last_used_at` | datetime | NOT NULL | Updated on each use |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Indexes**:
- `index_device_fingerprints_on_user_id`
- `index_device_fingerprints_on_fingerprint_hash`
- `index_device_fingerprints_on_remember_token`
- `index_device_fingerprints_on_last_used_at` (for stale device cleanup)

**Fingerprint Components** (Multi-layer approach):
1. **Base Layer**: User-Agent + IP address
2. **Enhanced Layer**: Accept-Language, Accept-Encoding, Timezone headers
3. **Modern Layer**: Sec-CH-UA client hints (Chrome/Edge)

**Logic**:
- Same fingerprint = recognized device → skip OTP challenge
- `remember_token` = stay logged in beyond session expiry
- Automatic token rotation for security

---

### 6. `rate_limit_logs` (Anti-Brute Force)

**Purpose**: Granular rate limiting per action and identifier

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_rate_limit_logs` table (no foreign key, uses identifier string).

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `identifier` | string | NOT NULL | Email, IP, or combination |
| `action` | enum | NOT NULL | See actions below |
| `attempts` | integer | DEFAULT 0 | Counter |
| `expires_at` | datetime | NOT NULL | Auto-cleanup time |
| `created_at` | datetime | NOT NULL | |

**Indexes**:
- `index_rate_limit_logs_on_identifier_and_action`
- `index_rate_limit_logs_on_expires_at`

**Actions**:
- `:passwordless_request` - Magic link/SMS generation
- `:passwordless_verify` - Token verification
- `:password_attempt` - Password login attempts
- `:otp_attempt` - TOTP/HOTP code validation
- `:login_attempt` - General login attempts

**Cleanup**: Automatic deletion of expired records via background job

**Background Job Example**:
```ruby
# app/jobs/better_auth/cleanup_rate_limits_job.rb
module BetterAuth
  class CleanupRateLimitsJob < ApplicationJob
    queue_as :default

    def perform
      # Delete expired rate limit records
      deleted_count = RateLimitLog.where('expires_at < ?', Time.current).delete_all
      Rails.logger.info("BetterAuth: Cleaned up #{deleted_count} expired rate limit records")
    end
  end
end

# Run daily via cron or whenever (sidekiq-cron, etc.)
# CleanupRateLimitsJob.perform_later
```

---

### 7. `audit_logs` (Optional Security Logging)

**Purpose**: Comprehensive event tracking for security analysis

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_audit_logs` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NULL, FK → users | NULL for failed attempts |
| `event_type` | enum | NOT NULL | See events below |
| `status` | enum | NOT NULL | `:success` or `:failed` |
| `ip_address` | string | NULL | Request IP |
| `user_agent` | text | NULL | Full UA string |
| `metadata` | jsonb | NULL | Additional context |
| `created_at` | datetime | NOT NULL | |

**Indexes**:
- `index_audit_logs_on_user_id`
- `index_audit_logs_on_event_type`
- `index_audit_logs_on_created_at`

**Event Types** (29 total, synchronized with Events system and Webhooks):
- `:login` - Successful login
- `:login_failed` - Failed login attempt
- `:logout` - User logout
- `:signup` - New user registration
- `:passwordless_requested` - Magic link/SMS requested
- `:passwordless_verified` - Token verified successfully
- `:passwordless_failed` - Invalid token
- `:password_changed` - Password updated
- `:password_reset_requested` - Password reset initiated
- `:password_reset_completed` - Password reset completed
- `:email_confirmed` - Email verification completed
- `:otp_enabled` - 2FA turned on
- `:otp_disabled` - 2FA turned off
- `:otp_verified` - OTP code verified
- `:otp_failed` - OTP code failed
- `:recovery_code_used` - Backup code consumed
- `:device_added` - New device recognized    VERIFICA: non possiamo permettere un numero preciso di device? aggiungendo una tabella e aggiungendo un campo nell'initializer
- `:device_revoked` - Device removed from trusted
- `:device_trusted` - Device added to trusted list
- `:account_suspended` - Account suspended by admin
- `:account_unsuspended` - Account restored by admin
- `:account_locked` - Auto-locked after failed attempts
- `:account_unlocked` - Account unlocked
- `:oauth_linked` - OAuth provider linked
- `:oauth_unlinked` - OAuth provider removed
- `:webauthn_registered` - New passkey added
- `:webauthn_revoked` - Passkey deleted
- `:session_created` - New session started
- `:session_revoked` - Session terminated
- `:team_created` - New team/organization
- `:team_deleted` - Team deleted
- `:team_member_added` - User joined team
- `:team_member_removed` - User left team
- `:team_member_role_changed` - Role updated

**Metadata Examples**:
```ruby
# Login event
{
  "method": "passwordless",  # or "password", "oauth", "webauthn"
  "device_type": "mobile",
  "browser": "Chrome 120",
  "os": "iOS 17",
  "location": {
    "country": "US",
    "city": "San Francisco",
    "lat": 37.7749,
    "lon": -122.4194
  }
}

# Failed login
{
  "reason": "invalid_credentials",  # or "account_locked", "account_suspended"
  "attempts": 3,
  "email": "user@example.com"
}

# OTP event
{
  "otp_type": "totp",  # or "hotp"
  "recovery_code": false,
  "device_remembered": true
}

# Admin action
{
  "admin_id": 123,
  "admin_email": "admin@example.com",
  "reason": "Spam activity detected",
  "duration": "permanent"  # or "24h", "7d", etc.
}
```

**Query Examples**:
```ruby
# All failed login attempts in last 24h
AuditLog.where(event_type: :login_failed)
        .where('created_at > ?', 24.hours.ago)

# User's complete auth history
user.audit_logs.order(created_at: :desc)

# Successful logins from specific IP
AuditLog.where(event_type: :login, status: :success, ip_address: '1.2.3.4')

# All admin actions
AuditLog.where(event_type: [:account_suspended, :account_unsuspended])
        .where("metadata->>'admin_id' IS NOT NULL")

# Suspicious activity (multiple IPs for same user)
user.audit_logs.where(event_type: :login)
    .select(:ip_address).distinct.count > 5

# Device additions by location
AuditLog.where(event_type: :device_added)
        .where("metadata->>'location'->>'country' = ?", 'CN')
```

**Helper Methods**:
```ruby
class User < ApplicationRecord
  # Get recent activity
  def recent_activity(limit: 10)
    audit_logs.order(created_at: :desc).limit(limit)
  end

  # Detect anomalies
  def suspicious_activity?
    # Multiple failed attempts
    audit_logs.where(event_type: :login_failed)
              .where('created_at > ?', 1.hour.ago)
              .count > 3 ||
    # Login from new country
    last_login = audit_logs.where(event_type: :login).last
    previous_logins = audit_logs.where(event_type: :login)
                                .where.not(id: last_login.id)
                                .limit(10)

    last_country = last_login.metadata.dig('location', 'country')
    !previous_logins.any? { |log| log.metadata.dig('location', 'country') == last_country }
  end

  # Export activity log
  def export_audit_log(format: :csv)
    audit_logs.to_csv  # or to_json, to_pdf, etc.
  end
end
```

**Admin Dashboard Integration**:
```ruby
# In admin panel
class Admin::AuditLogsController < Admin::BaseController
  def index
    @logs = AuditLog.includes(:user)
                    .order(created_at: :desc)
                    .page(params[:page])

    # Filters
    @logs = @logs.where(event_type: params[:event_type]) if params[:event_type]
    @logs = @logs.where(user_id: params[:user_id]) if params[:user_id]
    @logs = @logs.where('created_at >= ?', params[:from]) if params[:from]
  end

  def export
    logs = AuditLog.where(/* filters */)
    send_data logs.to_csv, filename: "audit_log_#{Date.today}.csv"
  end
end
```

**Configuration**:
```ruby
config.audit_log_enabled = true  # Default: false
config.audit_log_retention = 90.days  # Auto-delete old logs
config.audit_log_events = [:login, :login_failed]  # Specific events only
config.audit_geolocation = true  # Lookup IP geolocation (requires service)
```

**Partitioning** (for high volume):
```ruby
# For large-scale apps, partition audit_logs by month
class AuditLog < ApplicationRecord
  self.table_name = -> { "audit_logs_#{Date.current.strftime('%Y_%m')}" }
end

# Create partitions via migration or cron job
```

---

---

### 8. `sessions` (Optional Multi-Device Session Management)

**Purpose**: Track and manage multiple active sessions per user across devices

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_sessions` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NOT NULL, FK → users | |
| `session_token` | string | NOT NULL, UNIQUE | SHA-256 hashed session identifier |
| `device_fingerprint_id` | bigint | NULL, FK → device_fingerprints | Link to recognized device |
| `ip_address` | string | NULL | IP at session creation |
| `user_agent` | text | NULL | Full UA string |
| `last_activity_at` | datetime | NOT NULL | Updated on each request |
| `expires_at` | datetime | NOT NULL | Configurable TTL |
| `revoked_at` | datetime | NULL | When manually logged out |
| `created_at` | datetime | NOT NULL | |

**Indexes**:
- `index_sessions_on_user_id`
- `index_sessions_on_session_token` (unique)
- `index_sessions_on_device_fingerprint_id` (for orphaned session queries)
- `index_sessions_on_last_activity_at`
- `index_sessions_on_expires_at`
- `index_sessions_on_revoked_at`

**Features**:
- List all active sessions for a user
- Revoke specific session (logout from another device)
- "Logout everywhere" except current
- Session activity tracking
- Automatic expiry cleanup

**Configuration**: `config.sessions_management = true` (default: `false`)

---

### 9. `oauth_identities` (Optional Social Login)

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_oauth_identities` table with `admin_id` foreign key.

**Purpose**: Store OAuth provider credentials and link social accounts to users

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NOT NULL, FK → users | |
| `provider` | string | NOT NULL | `:google`, `:github`, `:apple`, `:microsoft` |
| `provider_uid` | string | NOT NULL | User ID from OAuth provider |
| `access_token` | string | NULL | Encrypted OAuth access token |
| `refresh_token` | string | NULL | Encrypted refresh token |
| `token_expires_at` | datetime | NULL | Token expiration |
| `profile_data` | jsonb | NULL | Avatar, name, email from provider |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Indexes**:
- `index_oauth_identities_on_user_id`
- `index_oauth_identities_on_provider_and_provider_uid` (unique)

**Features**:
- Link multiple providers to same user (email matching)
- Auto-create user on first OAuth login
- Profile sync (avatar, display name)
- Token refresh automation
- Account unlinking

**Supported Providers**:
- Google (OAuth 2.0)
- GitHub (OAuth 2.0)
- Apple (Sign in with Apple)
- Microsoft (Azure AD)

**Configuration**: `config.oauth_enabled = true` (default: `false`)

---

### 10. `webauthn_credentials` (Optional Passkeys/Biometric Auth)

**Purpose**: Store WebAuthn credentials for passwordless biometric authentication

> **Custom Naming**: With `rails g better_auth:install Admin`, this becomes `admin_webauthn_credentials` table with `admin_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `user_id` | bigint | NOT NULL, FK → users | |
| `external_id` | string | NOT NULL, UNIQUE | WebAuthn credential ID |
| `public_key` | text | NOT NULL | Public key for verification |
| `sign_count` | bigint | DEFAULT 0 | Counter for replay protection |
| `credential_type` | enum | NOT NULL | `:platform` (Face ID) or `:cross_platform` (YubiKey) |
| `transports` | jsonb | NULL | Available transports (usb, nfc, ble, internal) |
| `name` | string | NULL | User-friendly name ("My iPhone", "YubiKey 5") |
| `last_used_at` | datetime | NULL | Track credential usage |
| `revoked_at` | datetime | NULL | When credential was revoked |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Indexes**:
- `index_webauthn_credentials_on_user_id`
- `index_webauthn_credentials_on_external_id` (unique)
- `index_webauthn_credentials_on_revoked_at` (for filtering active credentials)

**Features**:
- Platform authenticators (Face ID, Touch ID, Windows Hello)
- Cross-platform authenticators (YubiKey, security keys)
- Multiple credentials per user
- Credential management (add, remove, rename, revoke)
- Fallback to passwordless email if credential unavailable

**Credential Revocation**:
```ruby
# Revoke credential (e.g., lost device or security incident)
credential = user.webauthn_credentials.find(id)
credential.update!(revoked_at: Time.current)

# Only use active credentials for authentication
scope :active, -> { where(revoked_at: nil) }

# In authentication flow
def authenticate_with_webauthn(user, credential_response)
  credential = user.webauthn_credentials.active.find_by(external_id: credential_response.id)
  return nil if credential.nil? # Revoked or non-existent

  # Verify signature...
end
```

**Configuration**: `config.webauthn_enabled = true` (default: `false`)

---

### 11. `organizations` (Optional Multi-Tenancy)

**Purpose**: Enable organization/team workspace functionality for multi-tenancy

> **Custom Naming**: This is `organizations` by default. With `rails g better_auth:install Admin Team`, this becomes `teams` table instead.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `name` | string | NOT NULL | Organization display name |
| `slug` | string | NOT NULL, UNIQUE | URL-safe identifier |
| `owner_id` | bigint | NOT NULL, FK → users | Organization creator |
| `personal` | boolean | DEFAULT false | Personal workspace (1 member) |
| `settings` | jsonb | NULL | Organization-specific config |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Indexes**:
- `index_organizations_on_slug` (unique)
- `index_organizations_on_owner_id`

**Slug Validation**:
```ruby
# In Organization model (or Team if configured)
class Organization < ApplicationRecord
  validates :slug,
    presence: true,
    uniqueness: true,
    format: {
      with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/,
      message: "must be lowercase alphanumeric with hyphens (e.g., 'my-team-name')"
    },
    length: { minimum: 3, maximum: 63 }

  # Reserved slugs to prevent conflicts with routes
  RESERVED_SLUGS = %w[admin api auth help new edit settings billing].freeze
  validates :slug, exclusion: {
    in: RESERVED_SLUGS,
    message: "is reserved and cannot be used"
  }

  # Auto-generate slug from name if not provided
  before_validation :generate_slug, if: -> { slug.blank? && name.present? }

  private

  def generate_slug
    self.slug = name.parameterize
  end
end
```

---

### 12. `organization_members` (Organization Membership)

**Purpose**: Associate users with organizations and define roles

> **Custom Naming**: This is `organization_members` by default. With `rails g better_auth:install Admin Team`, this becomes `team_members` table with `admin_id` and `team_id` foreign keys.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `organization_id` | bigint | NOT NULL, FK → organizations | |
| `user_id` | bigint | NOT NULL, FK → users | |
| `role` | enum | NOT NULL | `:owner`, `:admin`, `:member` |
| `invited_by` | bigint | NULL, FK → users | Who sent invitation |
| `invited_at` | datetime | NULL | Invitation timestamp |
| `joined_at` | datetime | NULL | Acceptance timestamp |
| `created_at` | datetime | NOT NULL | |
| `updated_at` | datetime | NOT NULL | |

**Indexes**:
- `index_organization_members_on_organization_id_and_user_id` (unique)
- `index_organization_members_on_user_id`

**Roles**:
- `:owner` - Full control, can delete organization
- `:admin` - Manage members, settings
- `:member` - Basic access

---

### 13. `organization_invitations` (Pending Organization Invites)

**Purpose**: Track pending organization invitations

> **Custom Naming**: This is `organization_invitations` by default. With `rails g better_auth:install Admin Team`, this becomes `team_invitations` table with `team_id` foreign key.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `id` | bigint | PRIMARY KEY | |
| `organization_id` | bigint | NOT NULL, FK → organizations | |
| `email` | string | NOT NULL | Invitee email |
| `role` | enum | NOT NULL | Role upon acceptance |
| `token` | string | NOT NULL, UNIQUE | Invitation token (hashed) |
| `invited_by` | bigint | NOT NULL, FK → users | |
| `expires_at` | datetime | NOT NULL | Token expiration (7 days) |
| `accepted_at` | datetime | NULL | When invitation accepted |
| `created_at` | datetime | NOT NULL | |

**Indexes**:
- `index_organization_invitations_on_organization_id_and_email` (unique)
- `index_organization_invitations_on_token` (unique)
- `index_organization_invitations_on_expires_at`

**Configuration**: `config.organizations_enabled = true` (default: `false`)

---

## ActiveRecord Relationships

> **Custom Model Names**: The examples below use the default `User` and `Organization` models. If you installed with custom names (e.g., `rails g better_auth:install Admin Team`), all class names and associations will use your custom names:
> - `User` → `Admin`, `Account`, `Member`, etc.
> - `Organization` (default) → `Team`, `Workspace`, `Company`, etc.
> - All associations are automatically generated with the correct class names and foreign keys.
>
> **Example**: With `Admin` model, `has_many :passwordless_challenges` becomes `has_many :admin_passwordless_challenges, class_name: 'AdminPasswordlessChallenge', foreign_key: 'admin_id'`.

```ruby
class User < ApplicationRecord
  # Core associations
  has_many :passwordless_challenges, dependent: :destroy
  has_one :otp_settings, dependent: :destroy
  has_many :device_fingerprints, dependent: :destroy
  has_many :audit_logs, dependent: :nullify  # Keep audit logs for compliance

  # Optional associations (if features enabled)
  has_many :sessions, dependent: :destroy
  has_many :oauth_identities, dependent: :destroy
  has_many :webauthn_credentials, dependent: :destroy

  # Organizations (if organizations_enabled)
  has_many :organization_members, dependent: :destroy
  has_many :organizations, through: :organization_members
  has_many :owned_organizations, class_name: 'Organization', foreign_key: 'owner_id', dependent: :destroy

  # Scopes for account status
  scope :active, -> { where(suspended_at: nil, locked_at: nil) }
  scope :suspended, -> { where.not(suspended_at: nil) }
  scope :locked, -> { where.not(locked_at: nil) }
  scope :inactive, -> { where.not(suspended_at: nil).or(where.not(locked_at: nil)) }

  # Conditional includes based on config
  has_secure_password if column_names.include?('password_digest')
end

class OtpSettings < ApplicationRecord
  belongs_to :user
  has_many :otp_recovery_codes, dependent: :destroy
end

class PasswordlessChallenge < ApplicationRecord
  belongs_to :user
end

class DeviceFingerprint < ApplicationRecord
  belongs_to :user
  has_many :sessions, dependent: :nullify
end

class RateLimitLog < ApplicationRecord
  # No associations
end

class AuditLog < ApplicationRecord
  belongs_to :user, optional: true
end

class OtpRecoveryCode < ApplicationRecord
  belongs_to :otp_settings
end

# Optional models (loaded if features enabled)

class Session < ApplicationRecord
  belongs_to :user
  belongs_to :device_fingerprint, optional: true

  scope :active, -> { where(revoked_at: nil).where('expires_at > ?', Time.current) }
  scope :orphaned, -> { where(device_fingerprint_id: nil) }

  # Cleanup orphaned sessions (when device_fingerprint was deleted)
  # Run via background job: Session.orphaned.where('created_at < ?', 30.days.ago).destroy_all
end

class OauthIdentity < ApplicationRecord
  belongs_to :user

  encrypts :access_token, :refresh_token

  # Automatic token refresh
  def refresh_access_token!
    return unless refresh_token.present?
    return if token_expires_at.blank? || token_expires_at > 5.minutes.from_now

    response = BetterAuth::OauthService.refresh_token(self)
    update!(
      access_token: response[:access_token],
      refresh_token: response[:refresh_token] || refresh_token, # Some providers don't rotate refresh tokens
      token_expires_at: response[:expires_at]
    )
  end

  # Lazy refresh on API call
  def valid_access_token
    refresh_access_token! if token_expired?
    access_token
  end

  def token_expired?
    token_expires_at.present? && token_expires_at < Time.current
  end

  # Background job to refresh tokens proactively
  # Run daily: OauthIdentity.where('token_expires_at < ?', 1.day.from_now).find_each(&:refresh_access_token!)
end

class WebauthnCredential < ApplicationRecord
  belongs_to :user
end

class Organization < ApplicationRecord
  belongs_to :owner, class_name: 'User'
  has_many :organization_members, dependent: :destroy
  has_many :users, through: :organization_members
  has_many :organization_invitations, dependent: :destroy
end

class OrganizationMember < ApplicationRecord
  belongs_to :organization
  belongs_to :user
  belongs_to :invited_by, class_name: 'User', optional: true

  enum role: { owner: 0, admin: 1, member: 2 }
end

class OrganizationInvitation < ApplicationRecord
  belongs_to :organization
  belongs_to :invited_by, class_name: 'User'

  scope :pending, -> { where(accepted_at: nil).where('expires_at > ?', Time.current) }
end
```

---

## Core Features

### 1. Passwordless Authentication

**Email Magic Links**
- Generate unique UUID v4 token per request
- Send email with one-click verification link
- Configurable TTL (default: 15 minutes)
- Rate limiting: 5 requests per hour per email

**SMS OTP** (Optional)
- 6-digit numeric code
- SMS delivery via custom lambda/adapter (bring your own provider)
- Supports any SMS provider (Twilio, AWS SNS, Vonage, custom API, etc.)
- Same rate limiting as email
- Shorter TTL (default: 5 minutes)

**Flow**:
1. User enters email/phone
2. System generates `passwordless_challenge` record
3. Token sent via email/SMS
4. User clicks link or enters code
5. Token verified → session created
6. `verified_at` timestamp set, challenge invalidated

**Security**:
- Tokens hashed in database (SHA-256)
- Single-use only (`verified_at` prevents reuse)
- Automatic cleanup of expired challenges

---

### 2. Password Authentication (Optional)

**Hybrid Mode**: When `config.password_enabled = true`

**Setup**:
```bash
rails g better_auth:add_password
rails db:migrate
```

**Authentication Flow**:
1. User can choose to set a password during registration
2. Login form offers both options:
   - "Login with email" (passwordless magic link)
   - "Login with password" (traditional form)
3. If password is set, user can authenticate via either method

**Password Requirements** (configurable):
- Minimum length (default: 8 characters)
- Complexity rules (optional)
- Password history (prevent reuse)
- Expiration policy (optional)

**Security**:
- `bcrypt` for password hashing
- Configurable cost factor
- Rate limiting on password attempts
- Breach detection (optional integration with HaveIBeenPwned)

**Use Cases**:
- **Migration from Devise/Authlogic**: Gradual transition to passwordless
- **User Choice**: Let users decide their preferred method
- **Enterprise Requirements**: Some orgs require password policies
- **Offline-First Apps**: Password works when email delivery fails

**User Model Methods**:
```ruby
user.password_set?           # Check if user has a password
user.authenticate(password)  # Verify password (bcrypt)
user.password = "newpass"    # Set/update password
user.reset_password_token!   # Generate reset token
```

**Migration Path**:
```ruby
# Migrate from Devise
class MigrateFromDevise < ActiveRecord::Migration[7.0]
  def change
    # BetterAuth will use existing password_digest if present
    # No data migration needed if column already exists
  end
end

# Existing users keep passwords, new users can choose
```

---

### 3. TOTP/HOTP Multi-Factor Authentication

**Setup Wizard**
1. User requests TOTP activation
2. System generates encrypted secret
3. QR code generated for authenticator app
4. User scans and enters first code
5. 9 recovery codes generated (hashed, stored)
6. `otp_settings` created with `enabled_at` timestamp

**Authentication Flow**:
1. User completes passwordless step
2. System checks for `otp_settings.enabled_at`
3. If enabled → prompt for 6-digit code
4. Verify TOTP/HOTP code or recovery code
5. Grant full access

**Recovery Codes**:
- 9 codes per user
- Single-use, deleted after consumption
- User can regenerate anytime (invalidates old codes)
- Stored as bcrypt hashes

**Security**:
- TOTP secret encrypted at rest
- Time-based codes (30-second window, configurable)
- Optional: HOTP counter-based alternative

---

### 3. Device Recognition & Remember Me

**Device Fingerprinting**
- Multi-layer hash combining:
  - User-Agent + IP (base)
  - Accept-Language, Accept-Encoding, Timezone (enhanced)
  - Sec-CH-UA client hints (modern browsers)
- Hash stored in `fingerprint_hash` column

**Remember Me Flow**:
1. User completes authentication
2. Checks "Remember this device" option
3. System generates `remember_token` (UUID v4, encrypted)
4. Token stored in `device_fingerprints` table
5. Cookie set with token (HttpOnly, Secure, SameSite)

**Returning User**:
1. Cookie present → lookup `device_fingerprints`
2. Fingerprint matches → skip OTP challenge
3. Token valid → auto-login
4. Update `last_used_at`
5. Optional: rotate token periodically

**Device Management**:
- User dashboard to view/revoke devices
- Automatic cleanup of stale devices (configurable threshold)

---

### 4. Rate Limiting

**Granular Protection**:
- Per-action limits (configurable)
- Identifier-based: email, IP, or combined

**Identifier Strategies**:
```ruby
# Strategy 1: Email-based (user-level rate limiting)
# Use case: Prevent a specific user from brute-forcing
identifier = params[:email]
# Pro: User-specific, works across IPs
# Con: Attacker can try different emails from same IP

# Strategy 2: IP-based (device-level rate limiting)
# Use case: Block malicious IPs
identifier = request.remote_ip
# Pro: Blocks entire IP address
# Con: Shared IPs (VPN, NAT) affect multiple users

# Strategy 3: Combined (strictest, recommended for sensitive actions)
# Use case: Password attempts, OTP verification
identifier = "#{params[:email]}:#{request.remote_ip}"
# Pro: Most restrictive, prevents both user and IP abuse
# Con: User on mobile network (changing IPs) may hit limit faster

# Strategy 4: Fingerprint-based (for authenticated actions)
# Use case: API rate limiting for logged-in users
identifier = current_user.id.to_s
# Pro: Precise per-user limiting
# Con: Only works after authentication
```

**Configuration Example**:
```ruby
BetterAuth.configure do |config|
  config.rate_limits = {
    # Email-based: prevent same user from requesting multiple magic links
    passwordless_request: {
      max: 5,
      period: 1.hour,
      identifier: :email  # Uses params[:email]
    },

    # IP-based: prevent brute force from same IP
    login_attempt: {
      max: 10,
      period: 15.minutes,
      identifier: :ip  # Uses request.remote_ip
    },

    # Combined: strictest for password attempts
    password_attempt: {
      max: 5,
      period: 1.hour,
      identifier: :combined  # Uses "email:ip"
    },

    # User-based: for authenticated API calls
    api_request: {
      max: 1000,
      period: 1.hour,
      identifier: :user_id  # Uses current_user.id
    }
  }
end
```
- Automatic expiry and cleanup

**Default Limits**:
- Passwordless requests: 5/hour per email
- Passwordless verify: 10 attempts per token
- OTP attempts: 5 failures per session
- Login attempts: 10/hour per IP

**Implementation**:
- Atomic increment operations to prevent race conditions
- Uses `UPDATE rate_limit_logs SET attempts = attempts + 1 WHERE ...` with database-level locking
- Check threshold AFTER increment to ensure accurate count
- Block if threshold exceeded
- Return 429 Too Many Requests

**Example (atomic implementation with proper locking)**:
```ruby
# CRITICAL: Use database lock to prevent race conditions
RateLimitLog.transaction do
  # Find or create with lock to prevent duplicate key errors
  record = RateLimitLog.lock.find_or_create_by!(identifier: identifier, action: action) do |r|
    r.attempts = 0
    r.expires_at = period.from_now
  end

  # Atomically increment attempts
  record.increment!(:attempts)

  # Check limit AFTER increment
  if record.attempts > max_attempts
    raise BetterAuth::RateLimitExceeded.new(
      "Rate limit exceeded for #{action}",
      retry_after: record.expires_at - Time.current
    )
  end
end
```

**Alternative (PostgreSQL/MySQL INSERT ON CONFLICT)**:
```ruby
# PostgreSQL 9.5+ with upsert (more efficient)
connection.execute(<<~SQL)
  INSERT INTO rate_limit_logs (identifier, action, attempts, expires_at, created_at, updated_at)
  VALUES (#{connection.quote(identifier)}, #{connection.quote(action)}, 1,
          #{connection.quote(period.from_now)}, NOW(), NOW())
  ON CONFLICT (identifier, action)
  WHERE expires_at > NOW()
  DO UPDATE SET
    attempts = rate_limit_logs.attempts + 1,
    updated_at = NOW()
  RETURNING attempts;
SQL

# Then check if exceeded (requires unique index on [identifier, action, expires_at])
```

**Why This Matters**:
- Without `.lock`: Two concurrent requests can both call `find_or_create_by!` → duplicate key error
- Without transaction: Increment might not be atomic with check → race condition
- With `.lock`: Database row lock ensures serialized access

**Configuration**:
```ruby
BetterAuth.configure do |config|
  config.rate_limits = {
    passwordless_request: { max: 5, period: 1.hour },
    otp_attempt: { max: 5, period: 1.hour }
  }
end
```

---

### 5. Audit Logging (Optional)

**When Enabled**:
- Records all authentication events
- Captures IP, User-Agent, metadata
- Supports success/failure status
- Queryable via ActiveRecord

**Use Cases**:
- Security analysis
- Compliance (GDPR, SOC2)
- User activity tracking
- Anomaly detection

**Performance**:
- Async logging via ActiveJob
- Configurable retention policy
- Partitioned tables for large volumes

---

### 6. Session Management (Optional)

**Multi-Device Tracking**: When `config.sessions_management = true`

**Setup**:
```bash
rails g better_auth:add_sessions
rails db:migrate
```

**Features**:
- **Active Sessions List**: View all logged-in devices
- **Session Details**: IP address, device, last activity time
- **Remote Logout**: Revoke specific session from another device
- **Logout Everywhere**: Invalidate all sessions except current
- **Activity Tracking**: Monitor session usage patterns

**User Dashboard Example**:
```
Your Active Sessions:
1. Chrome on macOS (Current)
   Last active: 2 minutes ago
   Location: San Francisco, CA

2. Safari on iPhone
   Last active: 3 hours ago
   Location: San Francisco, CA
   [Revoke]

3. Firefox on Windows
   Last active: 2 days ago
   Location: New York, NY
   [Revoke]
```

**API Methods**:
```ruby
user.sessions.active                  # All non-revoked sessions
user.sessions.find(id).revoke!        # Logout specific session
user.sessions.revoke_all_except(current_session)  # Logout everywhere
```

**Security**:
- Session tokens encrypted in database
- Automatic expiry (configurable TTL)
- Background job cleans expired sessions
- Orphaned session cleanup (when device is revoked, sessions are nullified and auto-deleted after 30 days)

---

### 7. Email Confirmation (Optional)

**Email Verification**: When `config.email_confirmation_required = true`

**Setup**:
```bash
rails g better_auth:add_email_confirmation
rails db:migrate
```

**Migration Preview**:
```ruby
class AddEmailConfirmationToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    add_column :users, :email_verified_at, :datetime
    add_column :users, :unconfirmed_email, :string
    add_column :users, :confirmation_token, :string  # SHA-256 hashed
    add_column :users, :confirmation_sent_at, :datetime

    add_index :users, :confirmation_token, unique: true
    add_index :users, :unconfirmed_email, unique: true, where: "unconfirmed_email IS NOT NULL"
  end
end
```

**Registration Flow**:
1. User signs up with email
2. Account created with `email_verified_at = NULL`
3. Confirmation email sent with token
4. User clicks link → `email_verified_at` set
5. Account fully activated

**Email Change Flow**:
1. User updates email in settings
2. New email stored in `unconfirmed_email`
3. Confirmation sent to new address
4. User clicks link → `email` updated, `unconfirmed_email` cleared

**Features**:
- **Resend Confirmation**: User can request new email
- **Token Expiration**: Configurable (default: 24 hours)
- **Account Restrictions**: Unverified users have limited access
- **Skip Verification**: Admin can manually verify accounts

**Security**:
- Confirmation tokens are **hashed** (SHA-256) before storage in `confirmation_token` column
- Token sent in email is plaintext (UUID v4), never stored in plaintext in DB
- This prevents token theft if database is compromised
- Same strategy as `passwordless_challenges.token`

**User Model Methods**:
```ruby
user.confirmed?                    # Check if email verified
user.send_confirmation_email       # Resend confirmation
user.confirm!                      # Manual verification (admin)
user.pending_email_change?         # Check if email change pending
```

**Configuration**:
```ruby
config.email_confirmation_required = true  # Mandatory verification
config.email_confirmation_grace_period = 3.days  # Access before verification
config.email_confirmation_token_ttl = 24.hours
```

---

### 8. Security Alerts (Optional)

**Anomaly Detection & Notifications**: When `config.security_alerts = true`

**Trigger Events**:
- **New Device Login**: First time from unrecognized device
- **New Location**: Login from unusual geographic location
- **Password Changed**: User or admin changed password
- **2FA Enabled/Disabled**: TOTP settings modified
- **Failed Login Attempts**: Multiple failed logins (5+)
- **Account Recovery**: Password reset requested
- **Session Revoked**: Device logged out remotely

**Notification Channels**:
```ruby
config.security_alerts = {
  new_device_login: [:email],                    # Email only
  password_changed: [:email, :sms],              # Email + SMS
  suspicious_activity: [:email, :in_app],        # Email + in-app notification
  mfa_disabled: [:email, :sms, :in_app]          # All channels
}
```

**Email Example**:
```
Subject: New device login detected

Hi John,

We noticed a login to your account from a new device:

Device: Chrome on Windows
Location: London, UK (approximate)
IP Address: 203.0.113.42
Time: January 23, 2025 at 14:32 UTC

If this was you, you can safely ignore this email.

If you don't recognize this activity:
1. Change your password immediately
2. Review your active sessions
3. Enable two-factor authentication

[Review Account Activity]
```

**Detection Logic**:
- **Impossible Travel**: Login from NYC then Tokyo 1 hour later
- **Unusual Location**: Never logged in from this country
- **Device Change**: Different User-Agent fingerprint
- **Behavioral**: Login at unusual hour (3 AM when user typically 9-5)

**Configuration**:
```ruby
config.security_alerts_delivery = :async  # Send via background job
config.security_alerts_throttle = 1.hour  # Max 1 alert per hour
config.geolocation_enabled = true         # IP → Location lookup
```

---

### 9. Email System & Mailers

**Email Delivery Infrastructure**: Gestione completa di tutte le email del sistema di autenticazione.

**Setup**:
```bash
# Genera tutti i mailers + templates
rails g better_auth:mailers

# Output:
#   create  app/mailers/better_auth/application_mailer.rb
#   create  app/mailers/better_auth/passwordless_mailer.rb
#   create  app/mailers/better_auth/password_mailer.rb
#   create  app/mailers/better_auth/email_confirmation_mailer.rb
#   create  app/mailers/better_auth/security_alert_mailer.rb
#   create  app/mailers/better_auth/team_mailer.rb
#   create  app/views/better_auth/mailers/layout.html.erb
#   create  app/views/better_auth/mailers/layout.text.erb
#   create  app/views/better_auth/passwordless_mailer/*.html.erb (2 views)
#   create  app/views/better_auth/passwordless_mailer/*.text.erb (2 views)
#   ... (26 template files totali)
```

#### 9.1 Mailers Overview

**5 Mailers Generati**:

1. **PasswordlessMailer** - Magic link authentication
   - `magic_link_email(user, token, request)` - Link per login passwordless
   - `code_email(user, code, request)` - Codice 6 cifre via email

2. **PasswordMailer** - Password management
   - `reset_password_email(user, token)` - Link per reset password
   - `password_changed_email(user)` - Notifica cambio password completato

3. **EmailConfirmationMailer** - Email verification
   - `confirmation_email(user, token)` - Conferma email iniziale
   - `email_change_confirmation(user, new_email, token)` - Conferma cambio email
   - `resend_confirmation(user, token)` - Reinvio conferma

4. **SecurityAlertMailer** - Security notifications
   - `new_device_login(user, device, request)` - Login da nuovo device
   - `suspicious_activity(user, activity)` - Attività sospette
   - `password_changed(user, request)` - Password modificata
   - `mfa_enabled(user)` - 2FA attivato
   - `mfa_disabled(user)` - 2FA disattivato
   - `account_locked(user)` - Account bloccato
   - `account_suspended(user, reason)` - Account sospeso

5. **TeamMailer** - Team & organization emails
   - `invitation_email(invitation)` - Invito a team
   - `member_added(team_member)` - Nuovo membro aggiunto
   - `member_removed(team, email)` - Membro rimosso
   - `role_changed(team_member, old_role)` - Ruolo modificato

#### 9.2 Template Structure

**Layout Base** (`app/views/better_auth/mailers/layout.html.erb`):
```erb
<!DOCTYPE html>
<html>
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
      /* Tailwind-inspired inline styles */
      body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; }
      .container { max-width: 600px; margin: 0 auto; padding: 20px; }
      .header { background: #f9fafb; padding: 24px; border-radius: 8px 8px 0 0; }
      .content { background: white; padding: 32px; border: 1px solid #e5e7eb; }
      .button { display: inline-block; padding: 12px 24px; background: #3b82f6;
                color: white; text-decoration: none; border-radius: 6px; }
      .footer { padding: 20px; text-align: center; color: #6b7280; font-size: 14px; }
    </style>
  </head>
  <body>
    <div class="container">
      <div class="header">
        <h1 style="margin: 0; color: #111827;">
          <%= @app_name || "BetterAuth" %>
        </h1>
      </div>
      <div class="content">
        <%= yield %>
      </div>
      <div class="footer">
        <p>
          <%= t('better_auth.mailers.footer.company') %><br>
          <%= t('better_auth.mailers.footer.unsubscribe_html') %>
        </p>
      </div>
    </div>
  </body>
</html>
```

**Example Template** - Magic Link (`passwordless_mailer/magic_link_email.html.erb`):
```erb
<p style="margin-bottom: 16px;">
  <%= t('better_auth.mailers.passwordless.greeting', name: @user.name || 'Hi') %>,
</p>

<p style="margin-bottom: 24px;">
  <%= t('better_auth.mailers.passwordless.magic_link_body') %>
</p>

<p style="text-align: center; margin: 32px 0;">
  <%= link_to t('better_auth.mailers.passwordless.button_text'),
              @magic_link_url,
              class: 'button' %>
</p>

<p style="margin-top: 24px; color: #6b7280; font-size: 14px;">
  <%= t('better_auth.mailers.passwordless.expiration',
        duration: distance_of_time_in_words(@expires_in)) %>
</p>

<hr style="border: 0; border-top: 1px solid #e5e7eb; margin: 24px 0;">

<p style="color: #6b7280; font-size: 14px;">
  <%= t('better_auth.mailers.passwordless.manual_code_label') %>
</p>
<p style="font-family: monospace; font-size: 18px; letter-spacing: 2px; color: #111827;">
  <%= @verification_code %>
</p>

<p style="margin-top: 24px; padding: 12px; background: #fef3c7; border-left: 4px solid #f59e0b; font-size: 14px;">
  <strong><%= t('better_auth.mailers.security_notice.title') %></strong><br>
  <%= t('better_auth.mailers.security_notice.body') %>
</p>
```

**Text Version** (`passwordless_mailer/magic_link_email.text.erb`):
```erb
<%= t('better_auth.mailers.passwordless.greeting', name: @user.name || 'Hi') %>,

<%= t('better_auth.mailers.passwordless.magic_link_body') %>

Click here to sign in:
<%= @magic_link_url %>

This link expires in <%= distance_of_time_in_words(@expires_in) %>.

Or enter this code manually: <%= @verification_code %>

---

SECURITY NOTICE:
<%= t('better_auth.mailers.security_notice.body') %>

---
<%= t('better_auth.mailers.footer.company') %>
```

#### 9.3 Mailer Implementation Example

**PasswordlessMailer** (`app/mailers/better_auth/passwordless_mailer.rb`):
```ruby
module BetterAuth
  class PasswordlessMailer < ApplicationMailer
    def magic_link_email(user, token, request)
      @user = user
      @verification_code = token.slice(0, 8).upcase  # First 8 chars for manual entry
      @magic_link_url = verify_passwordless_url(token: token, host: request.host)
      @expires_in = BetterAuth.config.passwordless_token_ttl
      @request_ip = request.remote_ip
      @request_location = geolocate_ip(@request_ip) if BetterAuth.config.geolocation_enabled

      mail(
        to: user.email,
        subject: t('better_auth.mailers.passwordless.magic_link_subject',
                   app_name: app_name)
      )
    end

    def code_email(user, code, request)
      @user = user
      @code = code
      @expires_in = BetterAuth.config.passwordless_token_ttl

      mail(
        to: user.email,
        subject: t('better_auth.mailers.passwordless.code_subject',
                   code: code)
      )
    end

    private

    def geolocate_ip(ip)
      return nil unless BetterAuth.config.geolocation_service
      BetterAuth.config.geolocation_service.call(ip)
    rescue => e
      Rails.logger.error("Geolocation failed: #{e.message}")
      nil
    end
  end
end
```

**SecurityAlertMailer** (`app/mailers/better_auth/security_alert_mailer.rb`):
```ruby
module BetterAuth
  class SecurityAlertMailer < ApplicationMailer
    def new_device_login(user, device, request)
      @user = user
      @device = device
      @ip_address = request.remote_ip
      @location = geolocate_ip(@ip_address)
      @timestamp = Time.current
      @sessions_url = better_auth.sessions_url

      mail(
        to: user.email,
        subject: t('better_auth.mailers.security_alerts.new_device_subject')
      )
    end

    def suspicious_activity(user, activity)
      @user = user
      @activity = activity
      @recommended_actions = [
        t('better_auth.mailers.security_alerts.actions.change_password'),
        t('better_auth.mailers.security_alerts.actions.review_sessions'),
        t('better_auth.mailers.security_alerts.actions.enable_2fa')
      ]

      mail(
        to: user.email,
        subject: t('better_auth.mailers.security_alerts.suspicious_activity_subject'),
        priority: :high
      )
    end

    def account_locked(user)
      @user = user
      @unlock_url = better_auth.unlock_account_url(token: user.generate_unlock_token)

      mail(
        to: user.email,
        subject: t('better_auth.mailers.security_alerts.account_locked_subject')
      )
    end
  end
end
```

#### 9.4 Email Configuration

**Initializer Config**:
```ruby
# Email sender configuration
config.email_sender = "noreply@example.com"        # From address
config.email_reply_to = "support@example.com"      # Reply-to address
config.email_subject_prefix = "[MyApp]"            # Prefix for all subjects

# Email delivery
config.email_delivery_method = :async              # :sync or :async (ActiveJob)
config.email_queue = :default                      # ActiveJob queue name

# Email templates
config.email_layout = "better_auth/mailers/layout" # Custom layout path
config.app_name = "My Application"                 # Used in email headers

# URL generation
config.url_options = {
  host: "example.com",
  protocol: "https"
}

# Development overrides
if Rails.env.development?
  config.email_sender = "dev@localhost"
  config.url_options = { host: "localhost:3000", protocol: "http" }
end
```

**ActionMailer Integration** (`config/environments/production.rb`):
```ruby
# Production email configuration
config.action_mailer.delivery_method = :smtp
config.action_mailer.smtp_settings = {
  address: ENV['SMTP_ADDRESS'],
  port: 587,
  domain: ENV['SMTP_DOMAIN'],
  user_name: ENV['SMTP_USERNAME'],
  password: ENV['SMTP_PASSWORD'],
  authentication: :plain,
  enable_starttls_auto: true
}

# URL options for email links
config.action_mailer.default_url_options = {
  host: ENV['APP_HOST'],
  protocol: 'https'
}
```

#### 9.5 I18n Email Translations

**Email Locale Generator**:
```bash
rails g better_auth:locales
# Creates: config/locales/better_auth.mailers.en.yml
```

**Translation Keys** (`config/locales/better_auth.mailers.en.yml`):
```yaml
en:
  better_auth:
    mailers:
      footer:
        company: "© 2025 Your Company. All rights reserved."
        unsubscribe_html: "<a href='%{url}'>Unsubscribe</a> from security alerts"

      passwordless:
        magic_link_subject: "%{app_name} - Sign in to your account"
        code_subject: "Your login code is %{code}"
        greeting: "Hi %{name}"
        magic_link_body: "Click the button below to securely sign in to your account. This link expires in %{duration}."
        button_text: "Sign In to Your Account"
        expiration: "This link expires in %{duration}."
        manual_code_label: "Or enter this code manually:"

      security_alerts:
        new_device_subject: "New device login detected"
        suspicious_activity_subject: "Suspicious activity on your account"
        account_locked_subject: "Your account has been locked"
        actions:
          change_password: "Change your password immediately"
          review_sessions: "Review your active sessions"
          enable_2fa: "Enable two-factor authentication"

      security_notice:
        title: "Security Notice"
        body: "If you didn't request this, please contact support immediately."
```

#### 9.6 Email Preview (Development)

**Preview Generator**:
```bash
rails g better_auth:mailer_previews
# Creates: test/mailers/previews/better_auth/
```

**Example Preview** (`test/mailers/previews/better_auth/passwordless_mailer_preview.rb`):
```ruby
class BetterAuth::PasswordlessMailerPreview < ActionMailer::Preview
  def magic_link_email
    user = User.first || User.new(email: "demo@example.com", name: "Demo User")
    token = SecureRandom.uuid
    request = OpenStruct.new(
      host: "localhost:3000",
      remote_ip: "203.0.113.42"
    )

    BetterAuth::PasswordlessMailer.magic_link_email(user, token, request)
  end

  def code_email
    user = User.first || User.new(email: "demo@example.com")
    code = "ABC123"
    request = OpenStruct.new(remote_ip: "203.0.113.42")

    BetterAuth::PasswordlessMailer.code_email(user, code, request)
  end
end
```

**View Previews**:
```
Visit: http://localhost:3000/rails/mailers/better_auth/passwordless_mailer
```

#### 9.7 Email Testing

**RSpec Example** (`spec/mailers/better_auth/passwordless_mailer_spec.rb`):
```ruby
require 'rails_helper'

RSpec.describe BetterAuth::PasswordlessMailer, type: :mailer do
  describe '#magic_link_email' do
    let(:user) { create(:user, email: 'test@example.com') }
    let(:token) { SecureRandom.uuid }
    let(:request) { double('request', host: 'example.com', remote_ip: '1.2.3.4') }
    let(:mail) { described_class.magic_link_email(user, token, request) }

    it 'renders the headers' do
      expect(mail.subject).to include('Sign in')
      expect(mail.to).to eq([user.email])
      expect(mail.from).to eq([BetterAuth.config.email_sender])
    end

    it 'renders the body with magic link' do
      expect(mail.body.encoded).to include(token)
      expect(mail.body.encoded).to include('Sign In to Your Account')
    end

    it 'includes security notice' do
      expect(mail.body.encoded).to include('Security Notice')
    end
  end
end
```

#### 9.8 Background Job Integration

**Async Email Delivery** (quando `config.email_delivery_method = :async`):
```ruby
# BetterAuth invia automaticamente via ActiveJob
BetterAuth::PasswordlessMailer.magic_link_email(user, token, request).deliver_later

# Con priorità e scheduling
BetterAuth::SecurityAlertMailer
  .new_device_login(user, device, request)
  .deliver_later(queue: :urgent, priority: 10)

# Retry configuration in mailer
class ApplicationMailer < ActionMailer::Base
  rescue_from Net::SMTPServerBusy, with: :retry_delivery

  private

  def retry_delivery(exception)
    Rails.logger.warn("Email delivery failed: #{exception.message}")
    raise exception # ActiveJob will retry
  end
end
```

**ActiveJob Configuration**:
```ruby
# config/application.rb
config.active_job.queue_adapter = :sidekiq

# app/jobs/application_job.rb
class ApplicationJob < ActiveJob::Base
  retry_on Net::SMTPServerBusy, wait: :exponentially_longer, attempts: 5
  discard_on Net::SMTPFatalError
end
```

#### 9.9 Email Analytics & Tracking

**Optional Email Tracking** (se abilitato):
```ruby
# config/initializers/better_auth.rb
config.email_tracking_enabled = true
config.email_tracking_provider = :sendgrid # or :postmark, :mailgun

# Genera webhook controller
rails g better_auth:email_webhooks

# Tracker automatico per open/click rates
# POST /webhooks/better_auth/email/delivered
# POST /webhooks/better_auth/email/opened
# POST /webhooks/better_auth/email/clicked
```

**Migration per Email Tracking**:
```ruby
class AddEmailTrackingToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    add_column :users, :last_email_sent_at, :datetime
    add_column :users, :email_bounced, :boolean, default: false
    add_column :users, :bounce_reason, :string
  end
end
```

---

### 10. OAuth/Social Login (Optional)

**Social Authentication**: When `config.oauth_enabled = true`

**Setup**:
```bash
# Gemfile
gem 'omniauth-google-oauth2'
gem 'omniauth-github'

# Terminal
rails g better_auth:add_oauth
rails db:migrate
```

**Migration Preview**:
```ruby
class AddOauthToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    create_table :oauth_identities do |t|
      t.references :user, foreign_key: true, null: false
      t.string :provider, null: false
      t.string :provider_uid, null: false
      t.text :access_token  # Use text type for encrypted tokens
      t.text :refresh_token # Use text type for encrypted tokens
      t.datetime :token_expires_at
      t.jsonb :profile_data
      t.timestamps
    end

    add_index :oauth_identities, :user_id
    add_index :oauth_identities, [:provider, :provider_uid], unique: true
  end
end
```

**Note**: `access_token` and `refresh_token` columns use `text` type (not `string`) because Rails' `encrypts` API may produce longer encrypted values than the default 255-character string limit.

**Supported Providers**:
- **Google** - OAuth 2.0 (gmail, calendar scopes)
- **GitHub** - OAuth 2.0 (user, repo scopes)
- **Apple** - Sign in with Apple (email, name)
- **Microsoft** - Azure AD (office365, outlook)

**Configuration**:
```ruby
config.oauth_enabled = true
config.oauth_providers = [:google, :github, :apple]

# Provider credentials
config.oauth_google_client_id = ENV['GOOGLE_CLIENT_ID']
config.oauth_google_client_secret = ENV['GOOGLE_CLIENT_SECRET']

config.oauth_github_client_id = ENV['GITHUB_CLIENT_ID']
config.oauth_github_client_secret = ENV['GITHUB_CLIENT_SECRET']
```

**Authentication Flow**:
1. User clicks "Sign in with Google"
2. Redirected to Google consent screen
3. User approves scopes
4. Callback with OAuth code
5. Exchange code for access token
6. Fetch user profile from Google API
7. Create or link account by email
8. Sign in user

**Account Linking**:
```ruby
# Same email → auto-link accounts
user = User.find_by(email: oauth_profile.email)
if user
  user.oauth_identities.create!(
    provider: :google,
    provider_uid: oauth_profile.id,
    profile_data: { avatar: oauth_profile.picture, name: oauth_profile.name }
  )
else
  # Create new user from OAuth profile
  user = User.create!(email: oauth_profile.email)
  user.oauth_identities.create!(...)
end
```

**Profile Sync**:
```ruby
user.avatar_url  # From oauth_identities.profile_data
user.display_name  # From Google/GitHub profile
user.oauth_identities.pluck(:provider)  # [:google, :github]
```

**User Methods**:
```ruby
user.oauth_identities                    # All linked providers
user.oauth_identities.find_by(provider: :google)  # Specific provider
user.unlink_oauth_provider!(:github)     # Remove provider link
```

---

### 10. WebAuthn/Passkeys (Optional)

**Biometric Authentication**: When `config.webauthn_enabled = true`

**Setup**:
```bash
# Gemfile
gem 'webauthn'

# Terminal
rails g better_auth:add_webauthn
rails db:migrate
```

**Supported Authenticators**:
- **Platform**: Face ID, Touch ID, Windows Hello (device-bound)
- **Cross-Platform**: YubiKey, security keys (portable)

**Registration Flow**:
1. User clicks "Add Passkey"
2. System generates WebAuthn challenge
3. Browser prompts for biometric/PIN
4. Device creates key pair (private key stays on device)
5. Public key sent to server
6. Credential stored in `webauthn_credentials`

**Authentication Flow**:
1. User enters email
2. Server sends WebAuthn challenge
3. Browser prompts for biometric
4. Device signs challenge with private key
5. Server verifies signature with public key
6. User authenticated (no password needed!)

**User Experience**:
```
iOS/macOS: Touch ID or Face ID prompt
Android: Fingerprint or face unlock
Windows: Windows Hello (face, fingerprint, PIN)
```

**Multiple Credentials**:
```ruby
user.webauthn_credentials.create!(
  name: "My iPhone 15",
  credential_type: :platform
)

user.webauthn_credentials.create!(
  name: "YubiKey 5",
  credential_type: :cross_platform
)
```

**Configuration**:
```ruby
config.webauthn_enabled = true
config.webauthn_origin = "https://myapp.com"
config.webauthn_rp_name = "MyApp"
config.webauthn_require_resident_key = false  # Allow non-discoverable credentials
```

**Security**:
- Private keys never leave device
- Replay protection (sign_count)
- Phishing-resistant (origin binding)
- FIDO2 certified

---

### 11. Teams/Organizations (Optional)

**Multi-Tenancy**: When `config.teams_enabled = true`

**Setup**:
```bash
rails g better_auth:add_teams
rails db:migrate
```

**Features**:
- **Team Workspaces**: Users belong to multiple teams
- **Role-Based Access**: Owner, Admin, Member roles
- **Team Invitations**: Invite by email with token
- **Personal Workspaces**: Auto-created personal team
- **Team Switching**: UI to switch active team context

**Team Creation**:
```ruby
team = current_user.owned_teams.create!(
  name: "Acme Inc",
  slug: "acme-inc"
)

team.team_members.create!(
  user: current_user,
  role: :owner
)
```

**Invite Flow**:
```ruby
invitation = team.team_invitations.create!(
  email: "new@example.com",
  role: :member,
  invited_by: current_user,
  expires_at: 7.days.from_now
)

# Send email with invitation link
TeamMailer.invitation_email(invitation).deliver_later
```

**Accept Invitation**:
```ruby
invitation = TeamInvitation.find_by(token: params[:token])
if invitation&.pending?
  user = User.find_or_create_by(email: invitation.email)
  team.team_members.create!(user: user, role: invitation.role)
  invitation.update!(accepted_at: Time.current)
end
```

**Role Permissions**:
- **Owner**: Full control, billing, delete team
- **Admin**: Manage members, settings
- **Member**: View team, basic access

**Scoping**:
```ruby
# Controller
class ProjectsController < ApplicationController
  before_action :set_current_team

  def index
    @projects = current_team.projects  # Scoped to team
  end
end

# Model
class Project < ApplicationRecord
  belongs_to :team
end
```

**Configuration**:
```ruby
config.teams_enabled = true
config.teams_personal_workspace = true  # Auto-create personal team
config.teams_max_members = 50           # Limit per team
```

---

### 12. Admin Dashboard (Optional)

**Admin Interface**: When `config.admin_enabled = true`

**Setup** (no migration required):
```ruby
# config/initializers/better_auth.rb
config.admin_enabled = true
config.admin_path = "/admin/auth"  # Mount point

# config/routes.rb
mount BetterAuth::Admin::Engine, at: config.admin_path
```

**Features**:
- **User Management**: Search, view, suspend, delete users
- **Session Overview**: Active sessions across all users
- **Security Metrics**: Failed logins, rate limit hits
- **Audit Log Viewer**: Search and filter security events
- **Device Management**: Revoke suspicious devices
- **Team Management**: View all teams, members (if teams enabled)

**Dashboard Sections**:

1. **Users**
   - List all users (paginated)
   - Search by email, name
   - View user details (sessions, devices, OAuth providers)
   - Suspend/unsuspend accounts
   - Manually verify email
   - Reset 2FA

2. **Security**
   - Failed login attempts (last 24h)
   - Rate limit violations
   - Suspicious activity alerts
   - Geographic login heatmap

3. **Audit Log**
   - Filter by user, event type, date range
   - Export to CSV
   - Real-time event stream

4. **Settings**
   - View current configuration
   - Feature toggles (read-only)
   - Provider status (OAuth, SMS)

**Authorization**:
```ruby
# Integrate with existing authorization
BetterAuth::Admin.authenticate_with do
  authenticate_user!
  authorize! :manage, :better_auth_admin
end

# Or use Pundit
BetterAuth::Admin.authorize_with :pundit
```

**UI**:
- Responsive design (mobile-friendly)
- Dark mode support
- Built with ViewComponent
- Hotwire/Turbo for reactivity

**Configuration**:
```ruby
config.admin_enabled = false  # Default disabled
config.admin_path = "/admin/auth"
config.admin_authenticate_with = -> { authenticate_user! && current_user.admin? }
```

---

### 13. Background Jobs & Cleanup

**Automated Maintenance**: Sistema di pulizia automatica e manutenzione dei dati via ActiveJob.

**Setup**:
```bash
# I jobs sono inclusi nel gem, vanno solo schedulati
# Usa whenever, sidekiq-cron, o good_job per scheduling
```

#### 13.1 Jobs Overview

**5 Background Jobs Disponibili**:

1. **CleanupPasswordlessChallengesJob**
   - Elimina token passwordless scaduti o già verificati
   - Frequenza consigliata: ogni 1 ora
   - Retention: elimina dopo `passwordless_token_ttl` + grace period

2. **CleanupRateLimitsJob**
   - Pulisce rate limit logs obsoleti
   - Frequenza consigliata: ogni 24 ore
   - Retention: elimina dopo `rate_limit_window` + 7 giorni

3. **CleanupExpiredSessionsJob**
   - Rimuove sessioni scadute o revocate
   - Frequenza consigliata: ogni 6 ore
   - Retention: elimina dopo `remember_me_duration` + 30 giorni

4. **CleanupAuditLogsJob**
   - Archivia o elimina audit logs vecchi
   - Frequenza consigliata: ogni 7 giorni
   - Retention: configurable (default: 90 giorni), poi archivia

5. **RefreshOAuthTokensJob**
   - Rinnova OAuth tokens in scadenza automaticamente
   - Frequenza consigliata: ogni 12 ore
   - Esegue refresh 24h prima della scadenza

#### 13.2 Job Implementations

**CleanupPasswordlessChallengesJob**:
```ruby
# app/jobs/better_auth/cleanup_passwordless_challenges_job.rb
module BetterAuth
  class CleanupPasswordlessChallengesJob < ApplicationJob
    queue_as :maintenance

    def perform
      return unless BetterAuth.config.cleanup_jobs_enabled

      cutoff_time = BetterAuth.config.passwordless_token_ttl.ago
      grace_period = 1.hour # Keep verified challenges for debugging

      # Delete expired unverified challenges
      deleted_count = PasswordlessChallenge
        .where('created_at < ?', cutoff_time)
        .where(verified_at: nil)
        .delete_all

      # Delete old verified challenges (after grace period)
      verified_deleted = PasswordlessChallenge
        .where('verified_at < ?', cutoff_time - grace_period)
        .delete_all

      Rails.logger.info(
        "CleanupPasswordlessChallengesJob: deleted #{deleted_count} expired, " \
        "#{verified_deleted} verified challenges"
      )

      { deleted: deleted_count, verified_deleted: verified_deleted }
    end
  end
end
```

**CleanupRateLimitsJob**:
```ruby
# app/jobs/better_auth/cleanup_rate_limits_job.rb
module BetterAuth
  class CleanupRateLimitsJob < ApplicationJob
    queue_as :maintenance

    def perform
      return unless BetterAuth.config.cleanup_jobs_enabled

      retention_days = BetterAuth.config.rate_limit_retention_days || 7
      cutoff_time = retention_days.days.ago

      deleted_count = RateLimitLog
        .where('created_at < ?', cutoff_time)
        .delete_all

      Rails.logger.info(
        "CleanupRateLimitsJob: deleted #{deleted_count} rate limit logs " \
        "older than #{retention_days} days"
      )

      deleted_count
    end
  end
end
```

**CleanupExpiredSessionsJob**:
```ruby
# app/jobs/better_auth/cleanup_expired_sessions_job.rb
module BetterAuth
  class CleanupExpiredSessionsJob < ApplicationJob
    queue_as :maintenance

    def perform
      return unless BetterAuth.config.cleanup_jobs_enabled
      return unless BetterAuth.config.session_management

      # Delete expired sessions
      expired_cutoff = BetterAuth.config.remember_me_duration.ago
      expired_count = Session
        .where('expires_at < ?', Time.current)
        .delete_all

      # Delete orphaned sessions (no device fingerprint)
      orphaned_cutoff = 30.days.ago
      orphaned_count = Session
        .orphaned
        .where('created_at < ?', orphaned_cutoff)
        .delete_all

      # Delete revoked sessions (after grace period)
      revoked_count = Session
        .where.not(revoked_at: nil)
        .where('revoked_at < ?', 7.days.ago)
        .delete_all

      Rails.logger.info(
        "CleanupExpiredSessionsJob: deleted #{expired_count} expired, " \
        "#{orphaned_count} orphaned, #{revoked_count} revoked sessions"
      )

      {
        expired: expired_count,
        orphaned: orphaned_count,
        revoked: revoked_count
      }
    end
  end
end
```

**CleanupAuditLogsJob**:
```ruby
# app/jobs/better_auth/cleanup_audit_logs_job.rb
module BetterAuth
  class CleanupAuditLogsJob < ApplicationJob
    queue_as :maintenance

    def perform
      return unless BetterAuth.config.cleanup_jobs_enabled
      return unless BetterAuth.config.audit_logging

      retention_days = BetterAuth.config.audit_log_retention_days || 90
      cutoff_time = retention_days.days.ago

      if BetterAuth.config.audit_log_archival_enabled
        # Archive to cold storage before deletion
        archive_count = archive_old_logs(cutoff_time)

        # Then delete
        deleted_count = AuditLog
          .where('created_at < ?', cutoff_time)
          .delete_all

        Rails.logger.info(
          "CleanupAuditLogsJob: archived #{archive_count}, " \
          "deleted #{deleted_count} audit logs older than #{retention_days} days"
        )

        { archived: archive_count, deleted: deleted_count }
      else
        # Direct deletion (no archival)
        deleted_count = AuditLog
          .where('created_at < ?', cutoff_time)
          .delete_all

        Rails.logger.info(
          "CleanupAuditLogsJob: deleted #{deleted_count} audit logs " \
          "older than #{retention_days} days"
        )

        deleted_count
      end
    end

    private

    def archive_old_logs(cutoff_time)
      return 0 unless BetterAuth.config.audit_log_archival_storage

      # Export to S3, archive database, etc.
      logs_to_archive = AuditLog.where('created_at < ?', cutoff_time)

      logs_to_archive.find_in_batches(batch_size: 1000) do |batch|
        archival_data = batch.map(&:attributes)
        BetterAuth.config.audit_log_archival_storage.call(archival_data)
      end

      logs_to_archive.count
    end
  end
end
```

**RefreshOAuthTokensJob**:
```ruby
# app/jobs/better_auth/refresh_oauth_tokens_job.rb
module BetterAuth
  class RefreshOAuthTokensJob < ApplicationJob
    queue_as :default
    retry_on Net::HTTPError, wait: :exponentially_longer, attempts: 3

    def perform
      return unless BetterAuth.config.cleanup_jobs_enabled
      return unless BetterAuth.config.oauth_enabled

      # Find tokens expiring in next 24 hours
      expiring_soon = OauthIdentity
        .where('token_expires_at < ?', 24.hours.from_now)
        .where.not(refresh_token: nil)

      refreshed_count = 0
      failed_count = 0

      expiring_soon.find_each do |identity|
        begin
          refresh_oauth_token(identity)
          refreshed_count += 1
        rescue => e
          Rails.logger.error(
            "Failed to refresh OAuth token for user #{identity.user_id}: #{e.message}"
          )
          failed_count += 1

          # Notify user if refresh failed
          if BetterAuth.config.security_alerts
            BetterAuth::SecurityAlertMailer
              .oauth_refresh_failed(identity.user, identity.provider)
              .deliver_later
          end
        end
      end

      Rails.logger.info(
        "RefreshOAuthTokensJob: refreshed #{refreshed_count}, " \
        "failed #{failed_count} OAuth tokens"
      )

      { refreshed: refreshed_count, failed: failed_count }
    end

    private

    def refresh_oauth_token(identity)
      provider_config = BetterAuth.config.oauth_providers[identity.provider.to_sym]
      return unless provider_config

      # Use provider's OAuth client to refresh
      client = OAuth2::Client.new(
        provider_config[:client_id],
        provider_config[:client_secret],
        site: provider_config[:site] || default_site_for(identity.provider)
      )

      token = OAuth2::AccessToken.new(
        client,
        identity.access_token,
        refresh_token: identity.refresh_token
      )

      new_token = token.refresh!

      # Update stored tokens
      identity.update!(
        access_token: new_token.token,
        refresh_token: new_token.refresh_token || identity.refresh_token,
        token_expires_at: Time.at(new_token.expires_at)
      )
    end

    def default_site_for(provider)
      {
        google: 'https://accounts.google.com',
        github: 'https://github.com',
        microsoft: 'https://login.microsoftonline.com'
      }[provider.to_sym]
    end
  end
end
```

#### 13.3 Job Scheduling

**Using Sidekiq-Cron**:
```yaml
# config/schedule.yml
cleanup_passwordless_challenges:
  cron: "0 * * * *"  # Every hour
  class: "BetterAuth::CleanupPasswordlessChallengesJob"
  queue: maintenance

cleanup_rate_limits:
  cron: "0 2 * * *"  # Daily at 2 AM
  class: "BetterAuth::CleanupRateLimitsJob"
  queue: maintenance

cleanup_expired_sessions:
  cron: "0 */6 * * *"  # Every 6 hours
  class: "BetterAuth::CleanupExpiredSessionsJob"
  queue: maintenance

cleanup_audit_logs:
  cron: "0 3 * * 0"  # Weekly on Sunday at 3 AM
  class: "BetterAuth::CleanupAuditLogsJob"
  queue: maintenance

refresh_oauth_tokens:
  cron: "0 */12 * * *"  # Every 12 hours
  class: "BetterAuth::RefreshOAuthTokensJob"
  queue: default
```

**Using Whenever**:
```ruby
# config/schedule.rb (Whenever gem)
set :output, "log/cron.log"

every 1.hour do
  runner "BetterAuth::CleanupPasswordlessChallengesJob.perform_later"
end

every 1.day, at: '2:00 am' do
  runner "BetterAuth::CleanupRateLimitsJob.perform_later"
end

every 6.hours do
  runner "BetterAuth::CleanupExpiredSessionsJob.perform_later"
end

every :sunday, at: '3:00 am' do
  runner "BetterAuth::CleanupAuditLogsJob.perform_later"
end

every 12.hours do
  runner "BetterAuth::RefreshOAuthTokensJob.perform_later"
end
```

**Using GoodJob**:
```ruby
# config/initializers/good_job.rb
Rails.application.configure do
  config.good_job.cron = {
    cleanup_passwordless: {
      cron: "0 * * * *",
      class: "BetterAuth::CleanupPasswordlessChallengesJob"
    },
    cleanup_rate_limits: {
      cron: "0 2 * * *",
      class: "BetterAuth::CleanupRateLimitsJob"
    },
    cleanup_sessions: {
      cron: "0 */6 * * *",
      class: "BetterAuth::CleanupExpiredSessionsJob"
    },
    cleanup_audit_logs: {
      cron: "0 3 * * 0",
      class: "BetterAuth::CleanupAuditLogsJob"
    },
    refresh_oauth: {
      cron: "0 */12 * * *",
      class: "BetterAuth::RefreshOAuthTokensJob"
    }
  }
end
```

#### 13.4 Configuration

**Initializer Config**:
```ruby
# Enable/disable cleanup jobs globally
config.cleanup_jobs_enabled = true  # Default: true in production, false in dev

# Retention policies
config.rate_limit_retention_days = 7        # Keep rate limits for 7 days
config.audit_log_retention_days = 90        # Keep audit logs for 90 days
config.session_retention_days = 30          # Keep expired sessions for 30 days

# Audit log archival (optional)
config.audit_log_archival_enabled = false   # Default: false
config.audit_log_archival_storage = ->(data) {
  # Example: Upload to S3
  s3 = Aws::S3::Client.new
  s3.put_object(
    bucket: ENV['AUDIT_ARCHIVE_BUCKET'],
    key: "audit_logs/#{Date.today}/#{SecureRandom.uuid}.json",
    body: data.to_json,
    server_side_encryption: 'AES256'
  )
}

# OAuth token refresh
config.oauth_token_refresh_enabled = true   # Automatically refresh expiring tokens
config.oauth_token_refresh_threshold = 24.hours  # Refresh when < 24h remaining

# Environment-specific overrides
if Rails.env.development?
  config.cleanup_jobs_enabled = false  # Don't auto-cleanup in development
end
```

#### 13.5 Manual Execution

**Rails Console**:
```ruby
# Run cleanup jobs manually
BetterAuth::CleanupPasswordlessChallengesJob.perform_now
BetterAuth::CleanupRateLimitsJob.perform_now
BetterAuth::CleanupExpiredSessionsJob.perform_now
BetterAuth::CleanupAuditLogsJob.perform_now
BetterAuth::RefreshOAuthTokensJob.perform_now

# Run all cleanup jobs
[
  BetterAuth::CleanupPasswordlessChallengesJob,
  BetterAuth::CleanupRateLimitsJob,
  BetterAuth::CleanupExpiredSessionsJob,
  BetterAuth::CleanupAuditLogsJob
].each(&:perform_now)

# Check what would be deleted (dry run)
cutoff = 15.minutes.ago
PasswordlessChallenge.where('created_at < ?', cutoff).where(verified_at: nil).count
```

#### 13.6 Monitoring & Alerts

**Job Monitoring**:
```ruby
# Add instrumentation for job metrics
class BetterAuth::CleanupPasswordlessChallengesJob < ApplicationJob
  around_perform do |_job, block|
    start_time = Time.current
    result = block.call
    duration = Time.current - start_time

    # Log metrics
    Rails.logger.info(
      "CleanupPasswordlessChallengesJob completed in #{duration}s, " \
      "deleted #{result[:deleted]} records"
    )

    # Send to metrics service (DataDog, Prometheus, etc.)
    if defined?(Datadog)
      Datadog::Statsd.new.histogram(
        'better_auth.cleanup.passwordless_challenges.duration',
        duration
      )
      Datadog::Statsd.new.count(
        'better_auth.cleanup.passwordless_challenges.deleted',
        result[:deleted]
      )
    end
  end
end
```

**Failure Alerts**:
```ruby
# config/initializers/good_job.rb or sidekiq.rb
class ApplicationJob < ActiveJob::Base
  rescue_from StandardError do |exception|
    # Log error
    Rails.logger.error("Job failed: #{exception.message}")
    Rails.logger.error(exception.backtrace.join("\n"))

    # Send alert to Sentry/Rollbar
    if defined?(Sentry)
      Sentry.capture_exception(exception)
    end

    # Notify via Slack/PagerDuty for critical jobs
    if self.class.name.include?('BetterAuth') && Rails.env.production?
      SlackNotifier.notify(
        channel: '#alerts',
        text: "BetterAuth job failed: #{self.class.name}",
        color: 'danger'
      )
    end

    # Re-raise to trigger retry logic
    raise exception
  end
end
```

#### 13.7 Performance Optimization

**Batch Processing**:
```ruby
# For large datasets, use batching
class CleanupAuditLogsJob < ApplicationJob
  def perform
    cutoff_time = 90.days.ago

    # Process in batches to avoid memory issues
    AuditLog.where('created_at < ?', cutoff_time).find_in_batches(batch_size: 5000) do |batch|
      batch.each(&:destroy)  # or delete_all for speed

      # Add small delay to avoid DB overload
      sleep 0.1
    end
  end
end
```

**Database Optimization**:
```sql
-- Add indexes for cleanup queries
CREATE INDEX index_passwordless_challenges_on_created_at_and_verified_at
  ON passwordless_challenges (created_at, verified_at);

CREATE INDEX index_rate_limit_logs_on_created_at
  ON rate_limit_logs (created_at);

CREATE INDEX index_sessions_on_expires_at
  ON sessions (expires_at);

CREATE INDEX index_audit_logs_on_created_at
  ON audit_logs (created_at);
```

---

### 14. Webhooks & Events System

**Event-Driven Architecture**: Sistema di eventi e webhooks per integrare BetterAuth con servizi esterni.

**Setup**:
```bash
# Genera tabella webhook_deliveries e controller
rails g better_auth:add_webhooks
rails db:migrate
```

#### 14.1 Event Bus (In-App Events)

**Subscribe to Events**:
```ruby
# config/initializers/better_auth_events.rb
BetterAuth::Events.subscribe(:login) do |event|
  # event.user → User object
  # event.metadata → { ip: '1.2.3.4', device: '...', ... }

  # Example: Track in analytics
  Analytics.track(
    user_id: event.user.id,
    event: 'login',
    properties: event.metadata
  )
end

BetterAuth::Events.subscribe(:signup) do |event|
  # Send welcome email
  WelcomeMailer.welcome_email(event.user).deliver_later

  # Track conversion
  Analytics.track(
    user_id: event.user.id,
    event: 'signup',
    properties: { method: event.metadata[:method] }
  )
end
```

**Available Events** (34 total, synchronized with audit_logs):
```ruby
# Authentication Events
:login                     # Successful login
:login_failed              # Failed login attempt
:logout                    # User logged out
:signup                    # New user registration

# Passwordless
:passwordless_requested    # Magic link/code requested
:passwordless_verified     # Token verified successfully
:passwordless_failed       # Invalid token

# Password Management
:password_changed          # Password updated
:password_reset_requested  # Password reset initiated
:password_reset_completed  # Password reset completed

# Email Confirmation
:email_confirmed           # Email verification completed

# Multi-Factor Auth (OTP)
:otp_enabled               # 2FA turned on
:otp_disabled              # 2FA turned off
:otp_verified              # OTP code verified
:otp_failed                # OTP code failed
:recovery_code_used        # Backup code consumed

# Account Status
:account_suspended         # Account suspended by admin
:account_unsuspended       # Account restored by admin
:account_locked            # Auto-locked after failed attempts
:account_unlocked          # Account unlocked

# Device Management
:device_added              # New device recognized
:device_revoked            # Device removed
:device_trusted            # Device added to trusted list

# Sessions
:session_created           # New session started
:session_revoked           # Session terminated

# OAuth/Social Login
:oauth_linked              # OAuth provider linked
:oauth_unlinked            # OAuth provider removed

# WebAuthn/Passkeys
:webauthn_registered       # New passkey added
:webauthn_revoked          # Passkey deleted

# Teams (if enabled)
:team_created              # New team/organization
:team_deleted              # Team deleted
:team_member_added         # User joined team
:team_member_removed       # User left team
:team_member_role_changed  # Role updated
```

**Event Object Structure**:
```ruby
event = BetterAuth::Event.new(
  name: :user_login,
  user: user,
  metadata: {
    ip: request.remote_ip,
    user_agent: request.user_agent,
    device_fingerprint: device.fingerprint,
    location: { city: 'London', country: 'GB' },
    method: 'passwordless'  # or 'password', 'oauth', 'webauthn'
  },
  occurred_at: Time.current
)
```

#### 14.2 HTTP Webhooks

**Migration Preview**:
```ruby
class AddWebhooksToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    create_table :webhook_endpoints do |t|
      t.string :url, null: false
      t.string :secret_key, null: false  # ENCRYPTED: For HMAC signature verification
      t.jsonb :events, default: [], null: false  # Array of subscribed events
      t.boolean :active, default: true
      t.string :description
      t.timestamps
    end

    # Note: In WebhookEndpoint model:
    # encrypts :secret_key  # Rails 7+ encrypted attribute

    create_table :webhook_deliveries do |t|
      t.references :webhook_endpoint, foreign_key: true, null: false
      t.string :event_type, null: false
      t.jsonb :payload, null: false
      t.integer :response_code
      t.text :response_body
      t.integer :attempts, default: 0
      t.datetime :delivered_at
      t.datetime :next_retry_at
      t.string :error_message
      t.timestamps
    end

    add_index :webhook_endpoints, :url, unique: true
    add_index :webhook_deliveries, :event_type
    add_index :webhook_deliveries, [:webhook_endpoint_id, :created_at]
    add_index :webhook_deliveries, :next_retry_at, where: "next_retry_at IS NOT NULL"
  end
end
```

**Configure Webhook Endpoints**:
```ruby
# Via initializer
config.webhooks_enabled = true
config.webhook_endpoints = [
  {
    url: "https://api.example.com/webhooks/auth",
    events: [:user_login, :user_signup, :password_changed],
    secret: ENV['WEBHOOK_SECRET_1']
  },
  {
    url: "https://analytics.example.com/events",
    events: [:all],  # Subscribe to all events
    secret: ENV['WEBHOOK_SECRET_2']
  }
]

# Or via Rails console (dynamic)
WebhookEndpoint.create!(
  url: "https://slack.com/api/webhooks/ABC123",
  events: [:user_login_failed, :account_locked],
  secret_key: SecureRandom.hex(32),
  description: "Slack alerts for security events"
)
```

**Webhook Payload Format**:
```json
{
  "event": "user_login",
  "occurred_at": "2025-01-23T14:32:00Z",
  "data": {
    "user": {
      "id": 123,
      "email": "user@example.com",
      "created_at": "2024-06-15T10:00:00Z"
    },
    "metadata": {
      "ip": "203.0.113.42",
      "location": {
        "city": "London",
        "country": "GB"
      },
      "device": {
        "type": "desktop",
        "browser": "Chrome 120",
        "os": "macOS"
      },
      "method": "passwordless"
    }
  },
  "webhook_id": "wh_abc123",
  "delivery_id": "del_xyz789"
}
```

**Signature Verification** (HMAC SHA-256):
```ruby
# BetterAuth sends signature in header: X-BetterAuth-Signature
# Receiving endpoint should verify:

def verify_webhook_signature(payload, signature, secret)
  expected_signature = OpenSSL::HMAC.hexdigest(
    'SHA256',
    secret,
    payload
  )

  ActiveSupport::SecurityUtils.secure_compare(expected_signature, signature)
end

# Example controller action
class WebhooksController < ApplicationController
  skip_before_action :verify_authenticity_token

  def better_auth
    signature = request.headers['X-BetterAuth-Signature']
    payload = request.raw_post

    unless verify_webhook_signature(payload, signature, ENV['WEBHOOK_SECRET'])
      head :unauthorized
      return
    end

    event_data = JSON.parse(payload)
    process_auth_event(event_data)

    head :ok
  end

  private

  def process_auth_event(data)
    case data['event']
    when 'user_login'
      # Handle login event
    when 'account_locked'
      # Alert security team
    end
  end
end
```

#### 14.3 Webhook Delivery & Retries

**Delivery Service**:
```ruby
# app/services/better_auth/webhook_delivery_service.rb
module BetterAuth
  class WebhookDeliveryService
    MAX_ATTEMPTS = 5
    RETRY_SCHEDULE = [1.minute, 5.minutes, 30.minutes, 2.hours, 12.hours]

    def self.deliver(event)
      WebhookEndpoint.active.each do |endpoint|
        next unless endpoint.subscribes_to?(event.name)

        delivery = WebhookDelivery.create!(
          webhook_endpoint: endpoint,
          event_type: event.name,
          payload: build_payload(event, endpoint)
        )

        DeliverWebhookJob.perform_later(delivery.id)
      end
    end

    def self.build_payload(event, endpoint)
      {
        event: event.name,
        occurred_at: event.occurred_at,
        data: {
          user: sanitize_user_data(event.user),
          metadata: event.metadata
        },
        webhook_id: endpoint.id,
        delivery_id: SecureRandom.hex(8)
      }
    end

    def self.sanitize_user_data(user)
      {
        id: user.id,
        email: user.email,
        created_at: user.created_at
        # Never include password_digest, tokens, etc.
      }
    end
  end
end
```

**Delivery Job with Retries**:
```ruby
# app/jobs/better_auth/deliver_webhook_job.rb
module BetterAuth
  class DeliverWebhookJob < ApplicationJob
    queue_as :webhooks
    retry_on StandardError, wait: :polynomially_longer, attempts: 5

    def perform(delivery_id)
      delivery = WebhookDelivery.find(delivery_id)
      endpoint = delivery.webhook_endpoint

      # Build request
      signature = generate_signature(delivery.payload, endpoint.secret_key)

      response = HTTP
        .timeout(connect: 5, read: 10)
        .headers(
          'Content-Type' => 'application/json',
          'X-BetterAuth-Signature' => signature,
          'User-Agent' => "BetterAuth/#{BetterAuth::VERSION}"
        )
        .post(endpoint.url, json: delivery.payload)

      # Record success
      delivery.update!(
        response_code: response.code,
        response_body: response.body.to_s[0..1000],  # Truncate
        delivered_at: Time.current,
        attempts: delivery.attempts + 1
      )

      Rails.logger.info(
        "Webhook delivered: #{endpoint.url} " \
        "(event: #{delivery.event_type}, status: #{response.code})"
      )
    rescue => e
      delivery.increment!(:attempts)

      if delivery.attempts < MAX_ATTEMPTS
        # Schedule retry with exponential backoff
        retry_delay = RETRY_SCHEDULE[delivery.attempts - 1] || 24.hours
        delivery.update!(
          next_retry_at: retry_delay.from_now,
          error_message: e.message
        )

        DeliverWebhookJob.set(wait: retry_delay).perform_later(delivery_id)

        Rails.logger.warn(
          "Webhook delivery failed (attempt #{delivery.attempts}/#{MAX_ATTEMPTS}): " \
          "#{e.message}. Retry in #{retry_delay}."
        )
      else
        # Max attempts reached, give up
        delivery.update!(
          error_message: "Max attempts reached: #{e.message}"
        )

        Rails.logger.error(
          "Webhook delivery failed permanently: #{endpoint.url} " \
          "(event: #{delivery.event_type})"
        )

        # Notify admin
        if BetterAuth.config.webhook_failure_alerts
          AdminMailer.webhook_failure(delivery).deliver_later
        end
      end
    end

    private

    def generate_signature(payload, secret)
      OpenSSL::HMAC.hexdigest('SHA256', secret, payload.to_json)
    end
  end
end
```

#### 14.4 Webhook Management UI

**Admin Dashboard Section**:
```ruby
# Admin can:
# - View all webhook endpoints
# - Add/edit/delete endpoints
# - View delivery history
# - Manually retry failed deliveries
# - Test webhook delivery

# Example: /admin/auth/webhooks
```

**Manual Webhook Testing**:
```ruby
# Rails console
endpoint = WebhookEndpoint.first

# Send test event
test_event = BetterAuth::Event.new(
  name: :user_login,
  user: User.first,
  metadata: { test: true }
)

BetterAuth::WebhookDeliveryService.deliver(test_event)
```

#### 14.5 Configuration

**Initializer Config**:
```ruby
# Enable webhooks
config.webhooks_enabled = false  # Default disabled

# Webhook endpoints (can also be managed via DB)
config.webhook_endpoints = [
  {
    url: "https://api.example.com/webhooks/auth",
    events: [:user_login, :user_signup],
    secret: ENV['WEBHOOK_SECRET']
  }
]

# Retry configuration
config.webhook_max_attempts = 5
config.webhook_retry_schedule = [1.minute, 5.minutes, 30.minutes, 2.hours, 12.hours]
config.webhook_timeout = 10.seconds

# Failure alerts
config.webhook_failure_alerts = true  # Email admin on permanent failure

# Cleanup old deliveries
config.webhook_delivery_retention_days = 30  # Delete after 30 days
```

#### 14.6 Use Cases

**Example 1: Slack Notifications**:
```ruby
BetterAuth::Events.subscribe(:account_locked) do |event|
  SlackNotifier.notify(
    channel: '#security',
    text: "Account locked: #{event.user.email}",
    attachments: [{
      color: 'danger',
      fields: [
        { title: 'IP', value: event.metadata[:ip], short: true },
        { title: 'Attempts', value: event.metadata[:failed_attempts], short: true }
      ]
    }]
  )
end
```

**Example 2: Analytics Tracking**:
```ruby
BetterAuth::Events.subscribe(:all) do |event|
  # Send all auth events to analytics service
  Segment.track(
    user_id: event.user.id,
    event: "auth_#{event.name}",
    properties: event.metadata,
    timestamp: event.occurred_at
  )
end
```

**Example 3: CRM Sync**:
```ruby
BetterAuth::Events.subscribe(:user_signup) do |event|
  # Sync new user to CRM
  Hubspot::Contact.create(
    email: event.user.email,
    properties: {
      signup_method: event.metadata[:method],
      signup_ip: event.metadata[:ip],
      signup_date: event.occurred_at
    }
  )
end
```

**Example 4: Compliance Logging**:
```ruby
BetterAuth::Events.subscribe(:password_changed) do |event|
  # Log for compliance (GDPR, SOC2, etc.)
  ComplianceLogger.log(
    event_type: 'password_change',
    user_id: event.user.id,
    timestamp: event.occurred_at,
    requester_ip: event.metadata[:ip]
  )
end
```

---

### 15. IP Geolocation Service

**Location-Based Security**: Servizio di geolocalizzazione IP per security alerts e anomaly detection.

**Philosophy**: Lambda/adapter pattern (bring your own provider) - nessuna dipendenza hardcoded.

#### 15.1 Configuration

**Initializer Setup**:
```ruby
# Enable geolocation
config.geolocation_enabled = false  # Default: disabled

# Lambda pattern - choose your provider
config.geolocation_service = ->(ip) {
  # Return hash with location data
  # Expected format: { country:, city:, region:, latitude:, longitude: }

  # Example implementation (choose one provider below)
}

# Cache configuration
config.geolocation_cache_enabled = true
config.geolocation_cache_ttl = 24.hours
config.geolocation_cache_store = :redis  # or :memory, :file
```

#### 15.2 Provider Examples

**Provider 1: MaxMind GeoLite2** (Free, local database):
```ruby
# Gemfile
gem 'maxmind-geoip2'

# config/initializers/better_auth.rb
config.geolocation_service = ->(ip) {
  require 'maxmind/geoip2'

  db_path = Rails.root.join('db', 'GeoLite2-City.mmdb')
  reader = MaxMind::GeoIP2::Reader.new(database: db_path)

  begin
    record = reader.city(ip)
    {
      country: record.country.iso_code,
      country_name: record.country.name,
      city: record.city.name,
      region: record.subdivisions.most_specific.name,
      latitude: record.location.latitude,
      longitude: record.location.longitude,
      accuracy_radius: record.location.accuracy_radius
    }
  rescue MaxMind::GeoIP2::AddressNotFoundError
    nil  # IP not found in database
  ensure
    reader.close
  end
}

# Download database (free):
# https://dev.maxmind.com/geoip/geolite2-free-geolocation-data
```

**Provider 2: IPStack** (API-based, paid):
```ruby
# Gemfile
gem 'httparty'

# config/initializers/better_auth.rb
config.geolocation_service = ->(ip) {
  api_key = ENV['IPSTACK_API_KEY']
  url = "http://api.ipstack.com/#{ip}?access_key=#{api_key}"

  response = HTTParty.get(url, timeout: 2)
  data = JSON.parse(response.body)

  return nil if data['error']

  {
    country: data['country_code'],
    country_name: data['country_name'],
    city: data['city'],
    region: data['region_name'],
    latitude: data['latitude'],
    longitude: data['longitude'],
    zip: data['zip']
  }
rescue => e
  Rails.logger.error("IPStack geolocation failed: #{e.message}")
  nil
}

# Pricing: https://ipstack.com/product
# Free tier: 100 requests/month
```

**Provider 3: IPInfo** (API-based, freemium):
```ruby
# Gemfile
gem 'ipinfo'

# config/initializers/better_auth.rb
config.geolocation_service = ->(ip) {
  require 'ipinfo'

  client = IPinfo::create(ENV['IPINFO_TOKEN'])

  begin
    details = client.details(ip)
    city, region = details.city, details.region
    country = details.country
    lat, lon = details.latitude, details.longitude

    {
      country: country,
      city: city,
      region: region,
      latitude: lat,
      longitude: lon,
      timezone: details.timezone,
      org: details.org  # ISP/organization
    }
  rescue IPinfo::errors::IPInfoError => e
    Rails.logger.error("IPInfo lookup failed: #{e.message}")
    nil
  end
}

# Pricing: https://ipinfo.io/pricing
# Free tier: 50,000 requests/month
```

**Provider 4: IP2Location** (Local database + API):
```ruby
# Gemfile
gem 'ip2location_ruby'

# config/initializers/better_auth.rb
config.geolocation_service = ->(ip) {
  require 'ip2location_ruby'

  db_path = Rails.root.join('db', 'IP2LOCATION-LITE-DB5.BIN')
  locator = Ip2location.new.open(db_path)

  begin
    record = locator.get_all(ip)

    return nil if record['status'] != 'OK'

    {
      country: record['country_short'],
      country_name: record['country_long'],
      city: record['city'],
      region: record['region'],
      latitude: record['latitude'].to_f,
      longitude: record['longitude'].to_f,
      zipcode: record['zipcode']
    }
  rescue => e
    Rails.logger.error("IP2Location failed: #{e.message}")
    nil
  ensure
    locator.close
  end
}

# Download: https://lite.ip2location.com/database/ip-country-region-city
```

#### 15.3 Caching Strategy

**Redis Cache** (recommended for production):
```ruby
# config/initializers/better_auth.rb
config.geolocation_cache_enabled = true
config.geolocation_cache_ttl = 24.hours
config.geolocation_cache_store = :redis

# Wrapper with caching
config.geolocation_service = ->(ip) {
  cache_key = "geoip:#{ip}"

  # Try cache first
  cached = Rails.cache.read(cache_key)
  return cached if cached

  # Lookup via provider (example: MaxMind)
  location = lookup_maxmind(ip)  # Your provider logic

  # Store in cache
  Rails.cache.write(cache_key, location, expires_in: 24.hours) if location

  location
}
```

**In-Memory Cache** (development):
```ruby
# Simple in-memory cache for development
GEOIP_CACHE = {}

config.geolocation_service = ->(ip) {
  return GEOIP_CACHE[ip] if GEOIP_CACHE.key?(ip)

  location = lookup_provider(ip)
  GEOIP_CACHE[ip] = location if location

  location
}
```

#### 15.4 Usage in BetterAuth

**Automatic Usage**:
```ruby
# BetterAuth automatically calls geolocation_service when:

# 1. Security Alerts (if enabled)
SecurityAlertMailer.new_device_login(user, device, request)
# → Email includes: "Location: London, UK"

# 2. Audit Logs (if audit_geolocation enabled)
AuditLog.create!(
  user: user,
  event_type: :login,
  ip_address: request.remote_ip,
  metadata: {
    location: BetterAuth.geolocate(request.remote_ip)
    # → { city: "London", country: "GB", ... }
  }
)

# 3. Anomaly Detection (impossible travel)
if user.detect_impossible_travel?(new_location, previous_location)
  # Trigger security alert
end
```

**Manual Usage**:
```ruby
# In your application code
location = BetterAuth.geolocate('203.0.113.42')
# => { country: "US", city: "San Francisco", latitude: 37.7749, ... }

# Check if location available
if location
  puts "Login from #{location[:city]}, #{location[:country]}"
end
```

#### 15.5 Privacy & Compliance

**GDPR Considerations**:
```ruby
# Option 1: Disable geolocation completely
config.geolocation_enabled = false

# Option 2: Anonymize IP before lookup
config.geolocation_anonymize_ip = true  # Mask last octet (e.g., 1.2.3.0)

config.geolocation_service = ->(ip) {
  # Anonymize IP for privacy
  anonymized_ip = ip.gsub(/\.\d+$/, '.0')  # 1.2.3.42 → 1.2.3.0

  lookup_provider(anonymized_ip)  # Less precise, more private
}

# Option 3: Store only country, not city
config.geolocation_precision = :country  # :country, :region, or :city
```

**Data Retention**:
```ruby
# Don't store location in audit logs (just use for alerts)
config.audit_geolocation = false  # Default: true if geolocation_enabled

# Even if stored, cleanup after retention period
config.audit_log_retention_days = 90  # Auto-delete old locations
```

#### 15.6 Fallback & Error Handling

**Graceful Degradation**:
```ruby
# BetterAuth NEVER fails if geolocation unavailable
config.geolocation_service = ->(ip) {
  begin
    timeout(2) do  # 2-second timeout
      lookup_provider(ip)
    end
  rescue Timeout::Error, StandardError => e
    Rails.logger.warn("Geolocation timeout for #{ip}: #{e.message}")
    nil  # Return nil, BetterAuth continues without location
  end
}

# Security alerts still work without location:
# "New device login detected" (no location shown)
# vs
# "New device login from London, UK" (with location)
```

**Localhost/Private IPs**:
```ruby
config.geolocation_service = ->(ip) {
  # Skip geolocation for private/local IPs
  return nil if ip.start_with?('127.', '192.168.', '10.', '172.')
  return nil if ip == '::1'  # IPv6 localhost

  # Only lookup public IPs
  lookup_provider(ip)
}
```

#### 15.7 Testing

**RSpec Example**:
```ruby
# spec/support/better_auth_helpers.rb
RSpec.configure do |config|
  config.before(:each) do
    # Mock geolocation in tests
    allow(BetterAuth).to receive(:geolocate).and_return(
      country: 'US',
      city: 'San Francisco',
      latitude: 37.7749,
      longitude: -122.4194
    )
  end
end

# Or per-test:
it 'detects login from London' do
  allow(BetterAuth).to receive(:geolocate).with('203.0.113.42').and_return(
    country: 'GB',
    city: 'London'
  )

  login_from_ip('203.0.113.42')
  expect(last_audit_log.metadata['location']['city']).to eq('London')
end
```

---

### 16. In-App Notifications System

**User Notifications**: Sistema di notifiche persistenti per eventi di autenticazione (senza ActionCable).

**Setup**:
```bash
rails g better_auth:add_notifications
rails db:migrate
```

#### 16.1 Database Schema

**Migration Preview**:
```ruby
class AddNotificationsToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    create_table :notifications do |t|
      t.references :user, foreign_key: true, null: false
      t.string :type, null: false  # Notification type/category
      t.string :title, null: false
      t.text :body
      t.jsonb :metadata, default: {}
      t.boolean :read, default: false
      t.datetime :read_at
      t.string :action_url  # Optional link
      t.timestamps
    end

    add_index :notifications, [:user_id, :read]
    add_index :notifications, [:user_id, :created_at]
    add_index :notifications, :type

    create_table :notification_preferences do |t|
      t.references :user, foreign_key: true, null: false
      t.string :notification_type, null: false
      t.boolean :email_enabled, default: true
      t.boolean :in_app_enabled, default: true
      t.boolean :sms_enabled, default: false
      t.timestamps
    end

    add_index :notification_preferences, [:user_id, :notification_type], unique: true, name: 'index_notif_prefs_on_user_and_type'
  end
end
```

#### 16.2 Notification Types

**Available Types** (aligned with security alerts):
```ruby
module BetterAuth
  module Notifications
    TYPES = {
      new_device_login: {
        title: 'New device login',
        severity: :info,
        default_enabled: true
      },
      password_changed: {
        title: 'Password changed',
        severity: :warning,
        default_enabled: true
      },
      suspicious_activity: {
        title: 'Suspicious activity detected',
        severity: :danger,
        default_enabled: true
      },
      account_locked: {
        title: 'Account locked',
        severity: :danger,
        default_enabled: true
      },
      mfa_enabled: {
        title: '2FA enabled',
        severity: :success,
        default_enabled: true
      },
      mfa_disabled: {
        title: '2FA disabled',
        severity: :warning,
        default_enabled: true
      },
      session_revoked: {
        title: 'Session terminated',
        severity: :info,
        default_enabled: false
      },
      oauth_linked: {
        title: 'Account linked',
        severity: :info,
        default_enabled: false
      }
    }.freeze
  end
end
```

#### 16.3 Creating Notifications

**Service Object**:
```ruby
# app/services/better_auth/notification_service.rb
module BetterAuth
  class NotificationService
    def self.notify(user:, type:, title:, body:, metadata: {}, action_url: nil)
      # Check user preferences
      pref = user.notification_preference_for(type)
      return unless pref&.in_app_enabled

      Notification.create!(
        user: user,
        type: type,
        title: title,
        body: body,
        metadata: metadata,
        action_url: action_url
      )
    end

    def self.notify_new_device(user, device, request)
      notify(
        user: user,
        type: 'new_device_login',
        title: 'New device login detected',
        body: "Login from #{device.browser} on #{device.os} (#{request.remote_ip})",
        metadata: {
          device_id: device.id,
          ip: request.remote_ip,
          location: BetterAuth.geolocate(request.remote_ip)
        },
        action_url: '/auth/sessions'
      )
    end
  end
end
```

**Automatic Creation** (integrated with events):
```ruby
# config/initializers/better_auth_events.rb
BetterAuth::Events.subscribe(:user_login) do |event|
  # Check if new device
  if event.metadata[:new_device]
    BetterAuth::NotificationService.notify_new_device(
      event.user,
      event.metadata[:device],
      event.metadata[:request]
    )
  end
end

BetterAuth::Events.subscribe(:password_changed) do |event|
  BetterAuth::NotificationService.notify(
    user: event.user,
    type: 'password_changed',
    title: 'Password changed successfully',
    body: "Your password was changed on #{Time.current.strftime('%B %d at %H:%M')}",
    metadata: { ip: event.metadata[:ip] }
  )
end
```

#### 16.4 User Interface

**Notification Badge** (polling-based, no ActionCable):
```erb
<!-- app/views/layouts/application.html.erb -->
<div class="notification-bell" data-controller="notifications">
  <span class="icon">🔔</span>
  <% if current_user.unread_notifications.any? %>
    <span class="badge"><%= current_user.unread_notifications.count %></span>
  <% end %>
</div>

<!-- JavaScript: poll every 30 seconds -->
<script>
  setInterval(() => {
    fetch('/auth/notifications/unread_count')
      .then(r => r.json())
      .then(data => {
        document.querySelector('.badge').textContent = data.count;
      });
  }, 30000);  // Poll every 30 seconds
</script>
```

**Notifications Dropdown**:
```erb
<!-- app/views/better_auth/notifications/index.html.erb -->
<div class="notifications-list">
  <h2>Notifications</h2>

  <% @notifications.each do |notification| %>
    <div class="notification <%= 'unread' unless notification.read? %>">
      <div class="notification-icon <%= notification.severity %>">
        <%= icon_for_type(notification.type) %>
      </div>

      <div class="notification-content">
        <h4><%= notification.title %></h4>
        <p><%= notification.body %></p>
        <span class="time"><%= time_ago_in_words(notification.created_at) %> ago</span>
      </div>

      <% if notification.action_url %>
        <%= link_to 'View', notification.action_url, class: 'btn-sm' %>
      <% end %>

      <% unless notification.read? %>
        <%= button_to 'Mark as read',
                      mark_as_read_notification_path(notification),
                      method: :patch,
                      class: 'btn-link' %>
      <% end %>
    </div>
  <% end %>
</div>
```

#### 16.5 API Endpoints

**Routes**:
```ruby
# config/routes.rb
namespace :auth do
  resources :notifications, only: [:index] do
    collection do
      get :unread_count
      post :mark_all_as_read
    end
    member do
      patch :mark_as_read
    end
  end

  resources :notification_preferences, only: [:index, :update]
end
```

**Controller**:
```ruby
# app/controllers/better_auth/notifications_controller.rb
module BetterAuth
  class NotificationsController < ApplicationController
    before_action :authenticate_user!

    def index
      @notifications = current_user.notifications
                                    .order(created_at: :desc)
                                    .page(params[:page])
                                    .per(20)
    end

    def unread_count
      count = current_user.notifications.where(read: false).count
      render json: { count: count }
    end

    def mark_as_read
      notification = current_user.notifications.find(params[:id])
      notification.update!(read: true, read_at: Time.current)
      head :ok
    end

    def mark_all_as_read
      current_user.notifications.where(read: false).update_all(
        read: true,
        read_at: Time.current
      )
      head :ok
    end
  end
end
```

#### 16.6 User Preferences

**Preferences UI**:
```erb
<!-- app/views/better_auth/notification_preferences/index.html.erb -->
<h2>Notification Preferences</h2>

<%= form_with url: update_notification_preferences_path, method: :patch do |f| %>
  <table>
    <thead>
      <tr>
        <th>Event</th>
        <th>Email</th>
        <th>In-App</th>
        <% if BetterAuth.config.sms_notifications %>
          <th>SMS</th>
        <% end %>
      </tr>
    </thead>
    <tbody>
      <% BetterAuth::Notifications::TYPES.each do |type, config| %>
        <tr>
          <td><%= config[:title] %></td>
          <td>
            <%= f.check_box "preferences[#{type}][email]",
                            checked: current_user.notification_pref(type).email_enabled %>
          </td>
          <td>
            <%= f.check_box "preferences[#{type}][in_app]",
                            checked: current_user.notification_pref(type).in_app_enabled %>
          </td>
          <% if BetterAuth.config.sms_notifications %>
            <td>
              <%= f.check_box "preferences[#{type}][sms]",
                              checked: current_user.notification_pref(type).sms_enabled %>
            </td>
          <% end %>
        </tr>
      <% end %>
    </tbody>
  </table>

  <%= f.submit 'Save Preferences' %>
<% end %>
```

#### 16.7 Configuration

**Initializer Config**:
```ruby
# Enable in-app notifications
config.notifications_enabled = true  # Default: true

# Polling interval (client-side)
config.notifications_polling_interval = 30.seconds

# Retention
config.notifications_retention_days = 90  # Auto-delete after 90 days

# Mark as read automatically after X days
config.notifications_auto_read_after = 7.days
```

#### 16.8 Cleanup Job

**Auto-Delete Old Notifications**:
```ruby
# app/jobs/better_auth/cleanup_notifications_job.rb
module BetterAuth
  class CleanupNotificationsJob < ApplicationJob
    queue_as :maintenance

    def perform
      retention_days = BetterAuth.config.notifications_retention_days || 90
      cutoff = retention_days.days.ago

      # Delete old read notifications
      deleted_count = Notification
        .where(read: true)
        .where('read_at < ?', cutoff)
        .delete_all

      # Auto-mark very old unread as read
      auto_read_days = BetterAuth.config.notifications_auto_read_after || 7.days
      Notification
        .where(read: false)
        .where('created_at < ?', auto_read_days.ago)
        .update_all(read: true, read_at: Time.current)

      Rails.logger.info("CleanupNotificationsJob: deleted #{deleted_count} old notifications")
    end
  end
end
```

---

### 17. Error Handling & Recovery

**Centralized Error Management**: Gerarchia eccezioni, error tracking, e fallback strategies.

#### 17.1 Exception Hierarchy

**BetterAuth Exceptions**:
```ruby
# lib/better_auth/exceptions.rb
module BetterAuth
  class Error < StandardError; end

  # Authentication Errors
  class AuthenticationError < Error; end
  class InvalidCredentials < AuthenticationError; end
  class AccountLocked < AuthenticationError; end
  class AccountSuspended < AuthenticationError; end
  class EmailNotConfirmed < AuthenticationError; end

  # Token Errors
  class TokenError < Error; end
  class TokenExpired < TokenError; end
  class TokenInvalid < TokenError; end
  class TokenAlreadyUsed < TokenError; end

  # Rate Limiting
  class RateLimitError < Error
    attr_reader :retry_after

    def initialize(message, retry_after: nil)
      super(message)
      @retry_after = retry_after
    end
  end
  class RateLimitExceeded < RateLimitError; end

  # Multi-Factor Auth
  class MfaError < Error; end
  class MfaRequired < MfaError; end
  class InvalidOtpCode < MfaError; end
  class RecoveryCodeInvalid < MfaError; end

  # OAuth Errors
  class OAuthError < Error; end
  class OAuthProviderError < OAuthError; end
  class OAuthTokenExpired < OAuthError; end

  # Delivery Errors
  class DeliveryError < Error; end
  class SmsDeliveryError < DeliveryError; end
  class EmailDeliveryError < DeliveryError; end

  # WebAuthn Errors
  class WebAuthnError < Error; end
  class WebAuthnVerificationFailed < WebAuthnError; end

  # Configuration Errors
  class ConfigurationError < Error; end
  class MissingConfiguration < ConfigurationError; end
end
```

#### 17.2 Error Tracking Integration

**Sentry Integration**:
```ruby
# config/initializers/better_auth.rb
config.error_tracking_enabled = true

config.error_tracking = ->(exception, context = {}) {
  if defined?(Sentry)
    Sentry.capture_exception(exception, extra: context)
  end
}

# BetterAuth automatically calls this for:
# - SMS delivery failures
# - Email delivery failures
# - OAuth refresh failures
# - Webhook delivery failures
# - Geolocation errors (non-critical)
```

**Rollbar Integration**:
```ruby
config.error_tracking = ->(exception, context = {}) {
  if defined?(Rollbar)
    Rollbar.error(exception, context)
  end
}
```

#### 17.3 Fallback Strategies

**SMS → Email Fallback**:
```ruby
config.sms_fallback_to_email = true  # Default: false

# If SMS delivery fails, automatically send email instead
begin
  BetterAuth::SmsService.send_code(user, code)
rescue BetterAuth::SmsDeliveryError => e
  if BetterAuth.config.sms_fallback_to_email
    Rails.logger.warn("SMS failed, falling back to email: #{e.message}")
    BetterAuth::PasswordlessMailer.code_email(user, code, request).deliver_later
  else
    raise e  # Re-raise if fallback disabled
  end
end
```

**OAuth Token Refresh Retry**:
```ruby
# Automatic retry with exponential backoff
begin
  refresh_oauth_token(identity)
rescue Net::HTTPError => e
  retry_count ||= 0
  if retry_count < 3
    retry_count += 1
    sleep(2 ** retry_count)  # 2s, 4s, 8s
    retry
  else
    # Final fallback: notify user
    BetterAuth::SecurityAlertMailer
      .oauth_refresh_failed(identity.user, identity.provider)
      .deliver_later

    raise BetterAuth::OAuthTokenExpired, "Failed to refresh after 3 attempts"
  end
end
```

**Geolocation Fallback**:
```ruby
config.geolocation_fallback = :country_only  # or :none

config.geolocation_service = ->(ip) {
  begin
    # Try full lookup
    full_lookup(ip)
  rescue => e
    if BetterAuth.config.geolocation_fallback == :country_only
      # Fallback to country-only lookup (faster, cheaper)
      country_only_lookup(ip)
    else
      nil  # No fallback
    end
  end
}
```

#### 17.4 Graceful Degradation

**Feature Toggles for Failures**:
```ruby
# If Redis down, disable rate limiting temporarily
config.rate_limiting_degradation = :warn  # :warn, :disable, or :error

begin
  check_rate_limit(identifier, action)
rescue Redis::CannotConnectError => e
  case BetterAuth.config.rate_limiting_degradation
  when :disable
    Rails.logger.warn("Rate limiting disabled: Redis unavailable")
    # Continue without rate limiting
  when :warn
    Rails.logger.error("Rate limiting failed: #{e.message}")
    BetterAuth.config.error_tracking.call(e)
    # Continue without rate limiting
  when :error
    raise BetterAuth::RateLimitError, "Rate limiting unavailable"
  end
end
```

#### 17.5 User-Friendly Error Messages

**Controller Error Handling**:
```ruby
# app/controllers/application_controller.rb
class ApplicationController < ActionController::Base
  rescue_from BetterAuth::RateLimitExceeded do |exception|
    render json: {
      error: 'Too many attempts',
      message: 'Please wait before trying again',
      retry_after: exception.retry_after
    }, status: :too_many_requests
  end

  rescue_from BetterAuth::AccountLocked do
    redirect_to unlock_account_path,
                alert: 'Your account has been locked. Please check your email for unlock instructions.'
  end

  rescue_from BetterAuth::TokenExpired do
    redirect_to login_path,
                alert: 'This link has expired. Please request a new one.'
  end

  rescue_from BetterAuth::SmsDeliveryError do |exception|
    BetterAuth.config.error_tracking.call(exception)

    redirect_to login_path,
                alert: 'Unable to send SMS. Please try email login instead.'
  end
end
```

#### 17.6 Configuration

**Initializer Config**:
```ruby
# Error tracking
config.error_tracking_enabled = true
config.error_tracking = ->(exception, context) {
  Sentry.capture_exception(exception, extra: context)
}

# Fallback strategies
config.sms_fallback_to_email = true
config.geolocation_fallback = :country_only
config.rate_limiting_degradation = :warn

# Retry configuration
config.sms_delivery_retries = 3
config.email_delivery_retries = 5
config.webhook_delivery_retries = 5

# Timeout configuration
config.sms_delivery_timeout = 5.seconds
config.geolocation_timeout = 2.seconds
config.webhook_timeout = 10.seconds
```

---

## Security Features

### Encryption

**Encrypted Fields**:
- `otp_settings.secret` - TOTP/HOTP seed (Rails 7+ encrypts API)
- `oauth_identities.access_token` - OAuth access tokens (Rails 7+ encrypts API)
- `oauth_identities.refresh_token` - OAuth refresh tokens (Rails 7+ encrypts API)
- `webhook_endpoints.secret_key` - Webhook HMAC secrets (Rails 7+ encrypts API)

**Hashed Fields** (SHA-256 with HMAC for lookup capability):
- `device_fingerprints.remember_token` - Long-lived remember me tokens
- `sessions.session_token` - Session identifiers
- `passwordless_challenges.token` - Magic link/SMS tokens
- `users.confirmation_token` - Email confirmation tokens

**Method**: Rails 7+ `encrypts` API or ActiveRecord Encryption gem

**Key Management**:
- `config/credentials.yml.enc` for production
- Environment variables for development

**Encryption Key Rotation Procedure**:

When you need to rotate encryption keys (e.g., after security incident or compliance requirement):

```ruby
# 1. Add new encryption key to credentials
# config/credentials.yml.enc
active_record_encryption:
  primary_key: NEW_PRIMARY_KEY  # New key
  deterministic_key: NEW_DETERMINISTIC_KEY
  key_derivation_salt: NEW_SALT
  previous:  # Keep old keys for decryption
    - primary_key: OLD_PRIMARY_KEY
      deterministic_key: OLD_DETERMINISTIC_KEY
      key_derivation_salt: OLD_SALT

# 2. Create migration to re-encrypt OTP secrets
class RotateOtpEncryptionKeys < ActiveRecord::Migration[7.0]
  def up
    OtpSettings.find_each do |otp|
      # Rails automatically decrypts with old key and re-encrypts with new key
      otp.save!
    end

    DeviceFingerprint.where.not(remember_token: nil).find_each do |device|
      device.save!  # Re-encrypt remember_token
    end
  end
end

# 3. Run migration
# rails db:migrate

# 4. After all records re-encrypted, remove old keys from credentials
```

**Important**:
- Never remove old keys before re-encrypting all data
- Test rotation procedure in staging first
- Monitor for decryption errors during rotation
- Keep audit log of key rotation events

---

### Token Hashing

**Strategy**: All tokens that require database lookup use **HMAC-SHA256** instead of plain SHA-256 for added security.

**Hashed Fields with HMAC**:
```ruby
# Token generation and hashing
plaintext_token = SecureRandom.uuid
hashed_token = OpenSSL::HMAC.hexdigest(
  'SHA256',
  Rails.application.secret_key_base,  # Secret pepper
  plaintext_token
)

# Store hashed_token in database
# Send plaintext_token to user (email, SMS, etc.)
# Never store plaintext_token in database
```

**Tokens Using HMAC-SHA256**:
- `passwordless_challenges.token` - Magic link/SMS tokens
- `users.confirmation_token` - Email confirmation tokens
- `device_fingerprints.remember_token` - Long-lived session tokens
- `sessions.session_token` - Session identifiers

**Recovery Codes Using bcrypt**:
- `otp_recovery_codes.code` - bcrypt (cost: 12)

**Why Different Algorithms**:
- **HMAC-SHA256**: Fast lookup, prevents rainbow table attacks via secret pepper
- **bcrypt**: Slow verification (intentional), password-like security for recovery codes
- **Plain SHA-256**: NEVER used (vulnerable to rainbow tables without salt/pepper)

**Token Lookup Example**:
```ruby
# User provides plaintext token
def verify_token(plaintext_token)
  hashed = OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, plaintext_token)

  challenge = PasswordlessChallenge.find_by(token: hashed)
  raise TokenInvalid unless challenge
  raise TokenExpired if challenge.expires_at < Time.current

  challenge
end
```

---

### CSRF Protection

- All authentication endpoints protected
- Token validation for POST/PUT/DELETE
- Integration with Rails `protect_from_forgery`

---

### Secure Defaults

- `HttpOnly` cookies (no JavaScript access)
- `Secure` flag (HTTPS only)
- `SameSite=Lax` (CSRF mitigation)
- Configurable session timeout
- **Session ID regeneration** after authentication (prevents session fixation attacks)

---

### Session Fixation Protection

**Attack Vector**: Attacker obtains valid session ID, tricks victim into using it, then hijacks authenticated session.

**BetterAuth Protection**:
```ruby
# ALWAYS regenerate session ID after successful authentication
def sign_in(user)
  reset_session  # Destroys old session ID, generates new one
  session[:user_id] = user.id
end
```

**Why This Matters**:
- Without `reset_session`: attacker's pre-generated session ID remains valid after victim logs in
- With `reset_session`: attacker's session ID becomes invalid, new ID is created

**Reference**: [OWASP Session Fixation](https://owasp.org/www-community/attacks/Session_fixation)

---

## Developer Experience

### Installation

#### Step 1: Add Gem

```bash
# Gemfile
gem 'better_auth'

# Terminal
bundle install
```

#### Step 2: Generate Initializer (FIRST!)

```bash
# Default installation (User + Organization models)
rails generate better_auth:install

# Custom model names
rails generate better_auth:install Admin           # Single custom model (Organization remains default)
rails generate better_auth:install Admin Team      # Custom primary + override to Team
rails generate better_auth:install Account Workspace  # Both custom
```

**Creates**:
- `config/initializers/better_auth.rb` - Configuration file with all options (including model names)
- `config/locales/better_auth.en.yml` - English translations
- Controller concern: `BetterAuth::Authenticatable`
- Helper methods (e.g., `current_admin`, `admin_signed_in?` if using Admin)

**Does NOT create migrations or views yet** - review config first!

**Model Name Arguments** (optional):
- First argument: Primary authenticatable model name (default: `User`)
- Second argument: Multi-tenancy model name (default: `Organization`)
- All generated migrations, models, routes, and helpers will use these names
- See "Model & Table Name Customization" section for full details

#### Step 3: Configure Features

Edit `config/initializers/better_auth.rb`:

```ruby
BetterAuth.configure do |config|
  # Model Names (READ-ONLY - set during installation via arguments)
  # Example: rails g better_auth:install Admin → config.user_class_name = 'Admin'
  config.user_class_name = 'User'  # Or 'Admin', 'Account', etc. (set during install)
  config.organization_class_name = 'Organization'  # Default multi-tenancy model (or 'Team', 'Workspace', etc.)

  # Derived model names (automatically generated from user_class_name)
  # config.session_class_name = 'UserSession' or 'AdminSession'
  # config.passwordless_class_name = 'UserPasswordlessChallenge' or 'AdminPasswordlessChallenge'
  # ... etc (see "Model & Table Name Customization" for full list)

  # Passwordless (always enabled)
  config.passwordless_delivery = :email  # Default delivery method
  # Note: For SMS, set config.sms_passwordless = true and run migration

  # Password Authentication (opt-in, requires migration)
  config.password_enabled = false # Set to true for hybrid mode

  # SMS Passwordless (opt-in, requires migration)
  config.sms_passwordless = false # Set to true if you want SMS support

  # OTP (opt-in, requires tables - included in base migrations)
  config.otp_enabled = false

  # Audit Logging (opt-in, requires migration)
  config.audit_log_enabled = false

  # Other settings...
end
```

#### Step 4: Generate Migrations

**Base migrations** (required, always run):

```bash
rails generate better_auth:migrations
```

**Creates 6 core tables**:
1. `users` (without sms_number)
2. `passwordless_challenges`
3. `otp_settings`
4. `otp_recovery_codes`
5. `device_fingerprints`
6. `rate_limit_logs`

**Then run**:

```bash
rails db:migrate
```

#### Step 5: Enable Optional Features (Progressive)

**Add SMS Passwordless** (if not enabled initially):

```bash
# 1. Update initializer
# config.sms_passwordless = true

# 2. Generate migration
rails generate better_auth:add_sms

# 3. Run migration
rails db:migrate
```

**Migration Preview**:
```ruby
class AddSmsPasswordlessToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    add_column :users, :sms_number, :string
    add_index :users, :sms_number
  end
end
```

**Add Audit Logging** (if needed later):

```bash
# 1. Update initializer
# config.audit_log_enabled = true

# 2. Generate migration
rails generate better_auth:add_audit_log

# 3. Run migration
rails db:migrate
```

**Migration Preview**:
```ruby
class AddAuditLogToBetterAuth < ActiveRecord::Migration[7.0]
  def change
    create_table :audit_logs do |t|
      t.references :user, foreign_key: true, null: true
      t.string :event_type, null: false
      t.string :status, null: false
      t.string :ip_address
      t.text :user_agent
      t.jsonb :metadata
      t.datetime :created_at, null: false
    end

    add_index :audit_logs, :user_id
    add_index :audit_logs, :event_type
    add_index :audit_logs, :created_at
  end
end
```

---

### Migration Rollback

All migrations are reversible:

```bash
# Rollback last migration
rails db:rollback

# Rollback specific feature
rails db:migrate:down VERSION=20250123_add_sms_passwordless_to_better_auth

# Remove all BetterAuth tables
rails generate better_auth:uninstall
rails db:migrate
```

---

### Views & Controllers Generation

BetterAuth provides generators to create controllers and views for all authentication flows.

#### Generate All Views & Controllers

```bash
rails generate better_auth:views
```

**Creates**:
- `app/controllers/better_auth/` - All authentication controllers
- `app/views/better_auth/` - All view templates (ERB)
- Routes automatically configured

**Generated Controllers & Views**:

1. **Sessions** (`sessions_controller.rb`)
   - `GET /auth/sign_in` - Login page
   - `POST /auth/sign_in` - Request passwordless/password login
   - `GET /auth/verify` - Verify magic link token
   - `DELETE /auth/sign_out` - Logout

2. **Registrations** (`registrations_controller.rb`)
   - `GET /auth/sign_up` - Registration page
   - `POST /auth/sign_up` - Create account

3. **Passwords** (`passwords_controller.rb`) - _if password_enabled = true_
   - `GET /auth/password/new` - Request password reset
   - `POST /auth/password` - Send reset email
   - `GET /auth/password/edit` - Reset password form
   - `PUT /auth/password` - Update password

4. **OTP** (`otp_controller.rb`) - _if otp_enabled = true_
   - `GET /auth/otp/setup` - QR code setup wizard
   - `POST /auth/otp/enable` - Enable 2FA
   - `GET /auth/otp/challenge` - Enter OTP code
   - `POST /auth/otp/verify` - Verify OTP
   - `GET /auth/otp/recovery` - Use recovery code
   - `DELETE /auth/otp` - Disable 2FA

5. **Email Confirmations** (`confirmations_controller.rb`) - _if email_confirmation_required = true_
   - `GET /auth/confirmation` - Confirm email via token
   - `POST /auth/confirmation/resend` - Resend confirmation email

6. **Sessions Management** (`sessions_management_controller.rb`) - _if sessions_management = true_
   - `GET /auth/sessions` - List active sessions
   - `DELETE /auth/sessions/:id` - Revoke specific session
   - `DELETE /auth/sessions` - Logout all other sessions

7. **Devices** (`devices_controller.rb`)
   - `GET /auth/devices` - List recognized devices
   - `DELETE /auth/devices/:id` - Revoke device
   - `POST /auth/devices/:id/rename` - Rename device

8. **OAuth** (`oauth_controller.rb`) - _if oauth_enabled = true_
   - `GET /auth/:provider` - Redirect to OAuth provider
   - `GET /auth/:provider/callback` - OAuth callback
   - `DELETE /auth/oauth/:provider` - Unlink provider

9. **WebAuthn** (`webauthn_controller.rb`) - _if webauthn_enabled = true_
   - `GET /auth/webauthn/new` - Registration challenge
   - `POST /auth/webauthn` - Register credential
   - `GET /auth/webauthn/challenge` - Authentication challenge
   - `POST /auth/webauthn/verify` - Verify credential
   - `DELETE /auth/webauthn/:id` - Revoke credential

10. **Teams** (`teams_controller.rb`) - _if teams_enabled = true_
    - `GET /teams` - List user's teams
    - `POST /teams` - Create team
    - `GET /teams/:id` - Team details
    - `PUT /teams/:id` - Update team
    - `DELETE /teams/:id` - Delete team
    - `GET /teams/:id/members` - Team members
    - `POST /teams/:id/invite` - Invite member
    - `DELETE /teams/:id/members/:user_id` - Remove member

#### Generate Specific View Sets

Generate only what you need:

```bash
# Core authentication only
rails generate better_auth:views:core

# Password authentication views
rails generate better_auth:views:passwords

# OTP/2FA views
rails generate better_auth:views:otp

# Session management views
rails generate better_auth:views:sessions

# OAuth views
rails generate better_auth:views:oauth

# WebAuthn views
rails generate better_auth:views:webauthn

# Teams views
rails generate better_auth:views:teams
```

#### View Templates

All views are generated with:
- **Responsive design** (mobile-first)
- **Tailwind CSS** classes (optional: Bootstrap or custom CSS)
- **Accessibility** (ARIA labels, keyboard navigation)
- **I18n ready** (uses translation keys)
- **Hotwire/Turbo** compatible
- **Flash messages** support
- **Error handling** UI

**Example Generated View** (`app/views/better_auth/sessions/new.html.erb`):

```erb
<div class="max-w-md mx-auto mt-8">
  <h1 class="text-2xl font-bold mb-6">
    <%= t('better_auth.forms.buttons.sign_in') %>
  </h1>

  <%= form_with url: better_auth.sign_in_path, method: :post, class: "space-y-4" do |f| %>
    <% if flash[:alert] %>
      <div class="bg-red-100 border border-red-400 text-red-700 px-4 py-3 rounded">
        <%= flash[:alert] %>
      </div>
    <% end %>

    <div>
      <%= f.label :email, t('better_auth.forms.email'), class: "block text-sm font-medium mb-1" %>
      <%= f.email_field :email, required: true, autofocus: true,
          class: "w-full px-3 py-2 border border-gray-300 rounded-md" %>
    </div>

    <% if BetterAuth.config.password_enabled %>
      <div>
        <%= f.label :password, t('better_auth.forms.password'), class: "block text-sm font-medium mb-1" %>
        <%= f.password_field :password,
            class: "w-full px-3 py-2 border border-gray-300 rounded-md" %>
      </div>

      <div class="text-sm">
        <%= link_to t('better_auth.forms.forgot_password'),
            better_auth.new_password_path, class: "text-blue-600 hover:underline" %>
      </div>
    <% end %>

    <div>
      <%= f.submit t('better_auth.forms.buttons.sign_in'),
          class: "w-full bg-blue-600 text-white px-4 py-2 rounded-md hover:bg-blue-700" %>
    </div>
  <% end %>

  <div class="mt-4 text-center text-sm">
    <%= t('better_auth.forms.no_account') %>
    <%= link_to t('better_auth.forms.buttons.sign_up'),
        better_auth.sign_up_path, class: "text-blue-600 hover:underline" %>
  </div>

  <% if BetterAuth.config.oauth_enabled %>
    <div class="mt-6">
      <div class="relative">
        <div class="absolute inset-0 flex items-center">
          <div class="w-full border-t border-gray-300"></div>
        </div>
        <div class="relative flex justify-center text-sm">
          <span class="px-2 bg-white text-gray-500">Or continue with</span>
        </div>
      </div>

      <div class="mt-4 grid grid-cols-2 gap-3">
        <% BetterAuth.config.oauth_providers.each do |provider| %>
          <%= link_to better_auth.oauth_authorize_path(provider),
              class: "flex justify-center items-center px-4 py-2 border border-gray-300 rounded-md hover:bg-gray-50" do %>
            <span class="capitalize"><%= provider %></span>
          <% end %>
        <% end %>
      </div>
    </div>
  <% end %>
</div>
```

#### Customize Views

After generation, customize views to match your app's design:

```bash
# Views are in your app, not the gem
app/views/better_auth/
├── sessions/
│   ├── new.html.erb          # Login page
│   └── otp_challenge.html.erb # 2FA challenge
├── registrations/
│   └── new.html.erb          # Sign up page
├── passwords/
│   ├── new.html.erb          # Request reset
│   └── edit.html.erb         # Reset form
├── otp/
│   ├── setup.html.erb        # QR code setup
│   └── recovery.html.erb     # Use recovery code
├── sessions_management/
│   └── index.html.erb        # Active sessions list
├── devices/
│   └── index.html.erb        # Device management
├── confirmations/
│   └── show.html.erb         # Confirmation success
├── oauth/
│   └── link.html.erb         # Link OAuth accounts
├── webauthn/
│   ├── new.html.erb          # Register passkey
│   └── index.html.erb        # Manage passkeys
└── teams/
    ├── index.html.erb        # Team list
    ├── show.html.erb         # Team details
    └── members.html.erb      # Team members
```

#### CSS Framework Options

Choose your preferred CSS framework during generation:

```bash
# Tailwind CSS (default)
rails generate better_auth:views --css=tailwind

# Bootstrap 5
rails generate better_auth:views --css=bootstrap

# No framework (custom CSS classes)
rails generate better_auth:views --css=none
```

#### JavaScript Integration

Views include stimulus controllers for:
- Form validation
- Password strength meter
- OTP input auto-focus
- WebAuthn browser API
- Clipboard copy (recovery codes)
- Device geolocation display

**Example Stimulus Controller** (`app/javascript/controllers/better_auth/otp_controller.js`):

```javascript
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input"]

  connect() {
    this.inputTargets[0]?.focus()
  }

  // Auto-advance to next input on digit entry
  advance(event) {
    const input = event.target
    const nextInput = input.nextElementSibling

    if (input.value.length === 1 && nextInput) {
      nextInput.focus()
    }
  }

  // Auto-submit when all 6 digits entered
  checkComplete() {
    const code = this.inputTargets.map(i => i.value).join('')
    if (code.length === 6) {
      this.element.requestSubmit()
    }
  }
}
```

#### Routes Configuration

After generating views, routes are automatically added to `config/routes.rb`:

```ruby
Rails.application.routes.draw do
  # BetterAuth routes
  better_auth_routes

  # Or manual configuration:
  namespace :better_auth, path: 'auth', as: 'better_auth' do
    # Sessions
    get 'sign_in', to: 'sessions#new'
    post 'sign_in', to: 'sessions#create'
    get 'verify', to: 'sessions#verify'
    delete 'sign_out', to: 'sessions#destroy'

    # Registrations
    get 'sign_up', to: 'registrations#new'
    post 'sign_up', to: 'registrations#create'

    # Passwords (if enabled)
    resource :password, only: [:new, :create, :edit, :update]

    # OTP (if enabled)
    resource :otp, only: [:show, :create, :destroy] do
      get :setup
      post :enable
      get :challenge
      post :verify
      get :recovery
    end

    # Sessions Management (if enabled)
    resources :sessions, only: [:index, :destroy]

    # Devices
    resources :devices, only: [:index, :destroy] do
      post :rename, on: :member
    end

    # Email Confirmations (if enabled)
    resource :confirmation, only: [:show] do
      post :resend
    end

    # OAuth (if enabled)
    get ':provider', to: 'oauth#authorize', as: :oauth_authorize
    get ':provider/callback', to: 'oauth#callback', as: :oauth_callback
    delete 'oauth/:provider', to: 'oauth#unlink', as: :oauth_unlink

    # WebAuthn (if enabled)
    resources :webauthn, only: [:index, :new, :create, :destroy] do
      get :challenge, on: :collection
      post :verify, on: :collection
    end

    # Teams (if enabled)
    resources :teams do
      resources :members, only: [:index, :destroy]
      post :invite, on: :member
    end
  end
end
```

---

### Configuration

**Initializer Example** (`config/initializers/better_auth.rb`):

```ruby
BetterAuth.configure do |config|
  # Passwordless
  config.passwordless_token_ttl = 15.minutes
  config.passwordless_delivery = :email # or :sms

  # Password Authentication (optional)
  config.password_enabled = false
  config.password_min_length = 8
  config.password_complexity = :medium # :low, :medium, :high
  config.password_breach_detection = false # HaveIBeenPwned integration
  config.bcrypt_cost = 12 # Higher = more secure but slower

  # OTP
  config.otp_enabled = true
  config.otp_issuer = "MyApp"
  config.totp_window = 30.seconds

  # Device Fingerprinting
  config.device_recognition = true
  config.fingerprint_components = [:user_agent, :ip, :headers, :client_hints]

  # Remember Me
  config.remember_me_enabled = true
  config.remember_me_duration = 30.days
  config.remember_token_rotation = 7.days

  # Rate Limiting
  config.rate_limits = {
    passwordless_request: { max: 5, period: 1.hour },
    passwordless_verify: { max: 10, period: 15.minutes },
    password_attempt: { max: 5, period: 15.minutes },
    otp_attempt: { max: 5, period: 1.hour }
  }

  # Audit Logging
  config.audit_log_enabled = false
  config.audit_log_retention = 90.days

  # SMS Delivery (if sms_passwordless enabled)
  # Custom lambda/adapter - bring your own SMS provider
  config.sms_delivery = ->(phone_number:, code:, context:) {
    # Example with Twilio
    # twilio_client = Twilio::REST::Client.new(ENV['TWILIO_ACCOUNT_SID'], ENV['TWILIO_AUTH_TOKEN'])
    # twilio_client.messages.create(
    #   from: ENV['TWILIO_PHONE_NUMBER'],
    #   to: phone_number,
    #   body: "Your verification code is: #{code}"
    # )

    # Example with AWS SNS
    # sns = Aws::SNS::Client.new(region: 'us-east-1')
    # sns.publish(
    #   phone_number: phone_number,
    #   message: "Your verification code is: #{code}"
    # )

    # Example with custom API
    # HTTParty.post('https://sms-api.example.com/send', {
    #   to: phone_number,
    #   message: "Your verification code is: #{code}",
    #   from: ENV['SMS_FROM_NUMBER']
    # })

    # Context includes: user, request, challenge
    # You can customize message based on context:
    # "#{code} is your #{context[:app_name]} verification code"
  }
end
```

---

### SMS Delivery Adapters

BetterAuth uses a **lambda pattern** for SMS delivery, allowing you to integrate any SMS provider without gem dependencies.

#### Twilio Example

```ruby
# Gemfile
gem 'twilio-ruby'

# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  config.sms_passwordless = true

  config.sms_delivery = ->(phone_number:, code:, context:) {
    require 'twilio-ruby'

    client = Twilio::REST::Client.new(
      ENV['TWILIO_ACCOUNT_SID'],
      ENV['TWILIO_AUTH_TOKEN']
    )

    client.messages.create(
      from: ENV['TWILIO_PHONE_NUMBER'],
      to: phone_number,
      body: "Your #{context[:app_name]} verification code is: #{code}. Valid for 5 minutes."
    )
  }
end
```

#### AWS SNS Example

```ruby
# Gemfile
gem 'aws-sdk-sns'

# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  config.sms_passwordless = true

  config.sms_delivery = ->(phone_number:, code:, context:) {
    require 'aws-sdk-sns'

    sns = Aws::SNS::Client.new(
      region: ENV['AWS_REGION'] || 'us-east-1',
      credentials: Aws::Credentials.new(
        ENV['AWS_ACCESS_KEY_ID'],
        ENV['AWS_SECRET_ACCESS_KEY']
      )
    )

    sns.publish(
      phone_number: phone_number,
      message: "Your verification code is: #{code}"
    )
  }
end
```

#### Vonage (Nexmo) Example

```ruby
# Gemfile
gem 'vonage'

# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  config.sms_passwordless = true

  config.sms_delivery = ->(phone_number:, code:, context:) {
    require 'vonage'

    client = Vonage::Client.new(
      api_key: ENV['VONAGE_API_KEY'],
      api_secret: ENV['VONAGE_API_SECRET']
    )

    client.sms.send(
      from: ENV['VONAGE_FROM_NUMBER'],
      to: phone_number,
      text: "Your verification code is: #{code}"
    )
  }
end
```

#### Custom HTTP API Example

```ruby
# Gemfile
gem 'httparty' # or use net/http

# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  config.sms_passwordless = true

  config.sms_delivery = ->(phone_number:, code:, context:) {
    require 'httparty'

    HTTParty.post(
      'https://sms-gateway.example.com/api/send',
      headers: {
        'Authorization' => "Bearer #{ENV['SMS_API_TOKEN']}",
        'Content-Type' => 'application/json'
      },
      body: {
        to: phone_number,
        from: ENV['SMS_FROM_NUMBER'],
        message: "Your verification code is: #{code}",
        app_name: context[:app_name]
      }.to_json
    )
  }
end
```

#### Background Job Example (Recommended for Production)

```ruby
# app/jobs/send_sms_job.rb
class SendSmsJob < ApplicationJob
  queue_as :default

  def perform(phone_number:, code:, context:)
    # Use any provider here
    client = Twilio::REST::Client.new(ENV['TWILIO_ACCOUNT_SID'], ENV['TWILIO_AUTH_TOKEN'])
    client.messages.create(
      from: ENV['TWILIO_PHONE_NUMBER'],
      to: phone_number,
      body: "Your verification code is: #{code}"
    )
  rescue => e
    # Handle errors, retry, log, etc.
    Rails.logger.error("SMS delivery failed: #{e.message}")
    raise # Let ActiveJob retry
  end
end

# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  config.sms_passwordless = true

  config.sms_delivery = ->(phone_number:, code:, context:) {
    # Queue job instead of sending directly
    SendSmsJob.perform_later(
      phone_number: phone_number,
      code: code,
      context: context
    )
  }
end
```

#### Context Object

The `context` hash passed to your lambda includes:

```ruby
{
  app_name: "MyApp",           # From config.app_name or Rails.application.class.name
  user: <User>,                # User model instance
  request: <ActionDispatch>,   # Rails request object (IP, User-Agent, etc.)
  challenge: <Challenge>,      # PasswordlessChallenge record
  delivery_method: :sms,       # Always :sms for SMS delivery
  locale: :en                  # User's locale (if i18n enabled)
}
```

**Usage**:
```ruby
config.sms_delivery = ->(phone_number:, code:, context:) {
  # Customize message per locale
  message = I18n.t('better_auth.sms.verification_code',
                   code: code,
                   app: context[:app_name],
                   locale: context[:locale])

  # Log for debugging
  Rails.logger.info("Sending SMS to #{phone_number} for user #{context[:user].id}")

  # Send SMS...
}
```

#### Error Handling

```ruby
config.sms_delivery = ->(phone_number:, code:, context:) {
  begin
    # Your SMS delivery code
    twilio_client.messages.create(...)
  rescue Twilio::REST::RestError => e
    # Log error
    Rails.logger.error("Twilio error: #{e.message}")

    # Optionally notify error tracking (Sentry, Rollbar, etc.)
    Sentry.capture_exception(e, extra: { phone_number: phone_number })

    # Re-raise to let BetterAuth handle retry logic
    raise BetterAuth::SmsDeliveryError, e.message
  end
}
```

---

### Controller Integration

**Example**:

```ruby
class ApplicationController < ActionController::Base
  include BetterAuth::Authenticatable

  before_action :require_authentication
end

class SessionsController < ApplicationController
  skip_before_action :require_authentication, only: [:new, :create]

  def new
    # Render login form
  end

  def create
    # Request passwordless challenge
    challenge = BetterAuth::PasswordlessService.request_challenge(
      email: params[:email],
      delivery_method: :email,
      request: request # for IP, User-Agent
    )

    if challenge.persisted?
      redirect_to root_path, notice: "Check your email for login link"
    else
      render :new, alert: challenge.errors.full_messages.join(", ")
    end
  end

  def verify
    # Verify token from email link
    session = BetterAuth::PasswordlessService.verify_challenge(
      token: params[:token],
      request: request
    )

    if session.authenticated?
      # Check if OTP required
      if session.requires_otp?
        redirect_to otp_challenge_path
      else
        sign_in(session.user)
        redirect_to dashboard_path
      end
    else
      redirect_to login_path, alert: "Invalid or expired link"
    end
  end
end
```

---

### Helper Methods

> **Custom Model Names**: If you installed with `rails g better_auth:install Admin`, the helper methods are automatically renamed:
> - `current_user` → `current_admin`
> - `authenticated?` → `admin_authenticated?` or `admin_signed_in?`
> - `require_authentication` → `require_admin_authentication` or `authenticate_admin!`
> - All other helpers follow the same pattern (`current_device` → `current_admin_device`, etc.)

**Available Methods** (default `User` model):

```ruby
# Authentication
current_user           # Returns User or nil (or current_admin for Admin model)
authenticated?         # Boolean check (or admin_signed_in? for Admin model)
require_authentication # Before action filter (or authenticate_admin! for Admin model)
sign_in(user)          # Create session
sign_out               # Destroy session

# Device Recognition
current_device         # Returns DeviceFingerprint or nil (or AdminDeviceFingerprint)
recognized_device?     # Boolean check
remember_device!(user) # Create remember_me token

# OTP
otp_enabled?           # Check if user has OTP
require_otp            # Force OTP challenge
```

**Example with Custom Model** (`Admin`):

```ruby
class DashboardController < ApplicationController
  before_action :authenticate_admin!  # Instead of require_authentication

  def index
    @admin = current_admin  # Instead of current_user
    @device = current_admin_device
  end

  def sensitive_action
    require_admin_otp  # Force OTP for admins
  end
end
```

---

### Testing Support

**RSpec Helpers**:

```ruby
RSpec.configure do |config|
  config.include BetterAuth::TestHelpers, type: :request
end

# In specs
describe "Dashboard" do
  it "requires authentication" do
    get dashboard_path
    expect(response).to redirect_to(login_path)
  end

  it "allows authenticated users" do
    user = create(:user)
    sign_in_as(user) # Test helper

    get dashboard_path
    expect(response).to be_successful
  end
end
```

---

### Internationalization (I18n)

BetterAuth supports full internationalization for all user-facing text.

**Setup**:

The `rails g better_auth:install` generator automatically creates `config/locales/better_auth.en.yml` with complete English translations for:

- **Email Templates**: Passwordless login, password reset, email confirmation, security alerts
- **SMS Messages**: Verification codes with custom formatting
- **Error Messages**: All authentication errors with placeholders
- **Flash Notifications**: Success/failure messages
- **Form Labels**: Input fields and buttons
- **Admin Dashboard**: Complete UI text
- **OTP Setup**: Two-factor authentication wizard
- **Session Management**: Device and session UI text
- **Team Management**: Invitations, roles, settings

**Adding Additional Languages**:

Copy `config/locales/better_auth.en.yml` to `better_auth.it.yml` (or your language code) and translate the values.

**Using Translations in Controllers**:

```ruby
class SessionsController < ApplicationController
  def create
    challenge = BetterAuth::PasswordlessService.request_challenge(...)

    if challenge.persisted?
      redirect_to root_path, notice: t('better_auth.notifications.login_success')
    else
      flash[:alert] = t('better_auth.errors.invalid_token')
      render :new
    end
  end
end
```

**Using Translations in Mailers**:

```ruby
class BetterAuth::PasswordlessMailer < ApplicationMailer
  def magic_link_email(user, token)
    @magic_link = verify_url(token: token)
    @ttl = BetterAuth.config.passwordless_token_ttl / 60 # minutes

    mail(
      to: user.email,
      subject: t('better_auth.mailers.passwordless.subject', app_name: app_name)
    )
  end
end
```

**Configuration**:

```ruby
# config/initializers/better_auth.rb
BetterAuth.configure do |config|
  config.app_name = "MyApp"
  config.default_locale = :en
  config.available_locales = [:en, :it, :es, :fr, :de]
end
```

**Translation Keys Structure**:

```
better_auth:
  mailers:           # Email templates (subject, body_html, body_text)
  sms:               # SMS message templates
  errors:            # Error messages (invalid_token, rate_limit_exceeded, etc.)
  notifications:     # Success messages (login_success, password_changed, etc.)
  forms:             # Form labels and buttons
  otp:               # OTP setup wizard text
  sessions:          # Session management UI
  teams:             # Team management UI
  admin:             # Admin dashboard UI
  time:              # Relative time formatting
```

---

## API Documentation

> **Custom Model Names**: The API methods below use generic parameters like `user:` and `team:`. With custom model names (e.g., `Admin`, `Organization`), these parameters still work the same way:
> - `BetterAuth::PasswordlessService.request_challenge(email:, ...)` works for both `User` and `Admin` models
> - `BetterAuth::SessionService.create(user:, ...)` accepts any authenticatable model instance (Admin, Account, Member, etc.)
> - `BetterAuth::TeamService.create_team(owner:, ...)` works with any configured team model (Organization, Workspace, Company, etc.)
>
> The services are **model-agnostic** and use the configured class names from the initializer internally.

### Public API

**Services**:

```ruby
# Passwordless Authentication
BetterAuth::PasswordlessService.request_challenge(email:, delivery_method:, request:)
BetterAuth::PasswordlessService.verify_challenge(token:, request:)

# Password Authentication (if enabled)
BetterAuth::PasswordService.authenticate(email:, password:, request:)
BetterAuth::PasswordService.reset_password_request(email:)
BetterAuth::PasswordService.reset_password(token:, new_password:)
BetterAuth::PasswordService.change_password(user:, old_password:, new_password:)

# OTP Management
BetterAuth::OtpService.setup(user:)
BetterAuth::OtpService.verify(user:, code:)
BetterAuth::OtpService.generate_recovery_codes(user:)

# Device Recognition
BetterAuth::DeviceService.fingerprint(request)
BetterAuth::DeviceService.recognize(user:, fingerprint:)
BetterAuth::DeviceService.remember(user:, fingerprint:, duration:)

# Session Management (if enabled)
BetterAuth::SessionService.create(user:, request:)
BetterAuth::SessionService.find_by_token(token:)
BetterAuth::SessionService.revoke(session:)
BetterAuth::SessionService.revoke_all(user:, except:)

# Email Confirmation (if enabled)
BetterAuth::EmailConfirmationService.send_confirmation(user:)
BetterAuth::EmailConfirmationService.confirm(token:)
BetterAuth::EmailConfirmationService.request_email_change(user:, new_email:)

# Security Alerts (if enabled)
BetterAuth::SecurityAlerts.detect_anomaly(user:, request:)
BetterAuth::SecurityAlerts.notify(user:, event:, channels:)

# OAuth (if enabled)
BetterAuth::OauthService.authenticate(provider:, code:, request:)
BetterAuth::OauthService.link_provider(user:, provider:, oauth_data:)
BetterAuth::OauthService.unlink_provider(user:, provider:)
BetterAuth::OauthService.refresh_token(oauth_identity:)

# WebAuthn (if enabled)
BetterAuth::WebauthnService.registration_options(user:)
BetterAuth::WebauthnService.register_credential(user:, credential:, name:)
BetterAuth::WebauthnService.authentication_options(user:)
BetterAuth::WebauthnService.verify_authentication(user:, credential:)

# Teams (if enabled)
BetterAuth::TeamService.create_team(owner:, name:, slug:)
BetterAuth::TeamService.invite_member(team:, email:, role:, invited_by:)
BetterAuth::TeamService.accept_invitation(token:, user:)
BetterAuth::TeamService.remove_member(team:, user:)

# Rate Limiting
BetterAuth::RateLimiter.check!(identifier:, action:)
BetterAuth::RateLimiter.reset(identifier:, action:)

# Webhooks & Events (if enabled)
BetterAuth::Events.subscribe(event_name) { |event| ... }
BetterAuth::Events.publish(event_name, user:, metadata:)
BetterAuth::WebhookDeliveryService.deliver(event)

# IP Geolocation (if enabled)
BetterAuth.geolocate(ip_address)  # Returns { country:, city:, latitude:, longitude:, ... }

# Notifications (if enabled)
BetterAuth::NotificationService.notify(user:, type:, title:, body:, metadata:)
BetterAuth::NotificationService.notify_new_device(user, device, request)

# Mailers
BetterAuth::PasswordlessMailer.magic_link_email(user, token, request)
BetterAuth::PasswordlessMailer.code_email(user, code, request)
BetterAuth::PasswordMailer.reset_password_email(user, token)
BetterAuth::PasswordMailer.password_changed_email(user)
BetterAuth::EmailConfirmationMailer.confirmation_email(user, token)
BetterAuth::EmailConfirmationMailer.email_change_confirmation(user, new_email, token)
BetterAuth::SecurityAlertMailer.new_device_login(user, device, request)
BetterAuth::SecurityAlertMailer.suspicious_activity(user, activity)
BetterAuth::SecurityAlertMailer.account_locked(user)
BetterAuth::TeamMailer.invitation_email(invitation)
BetterAuth::TeamMailer.member_added(team_member)
```

**Models**:

```ruby
# User
user.passwordless_challenges.active # Non-expired, unverified challenges
user.otp_enabled?                   # Check OTP status
user.device_fingerprints.active     # Non-expired devices

# Optional features
user.confirmed?                     # Email verified (if email_confirmation enabled)
user.sessions.active                # Active sessions (if sessions_management enabled)
user.oauth_identities               # Linked OAuth providers (if oauth enabled)
user.webauthn_credentials           # Registered passkeys (if webauthn enabled)
user.teams                          # User's teams (if teams enabled)
user.owned_teams                    # Teams user owns (if teams enabled)

# OtpSettings
otp_settings.generate_qr_code       # Returns QR code image
otp_settings.verify_code(code)      # Validate TOTP/HOTP
otp_settings.verify_recovery_code(code) # Validate backup code

# DeviceFingerprint
device.rotate_token!                # Generate new remember_token
device.revoke!                      # Invalidate device

# Session (if sessions_management enabled)
session.active?                     # Check if not revoked/expired
session.revoke!                     # Logout this session
session.device_info                 # User-Agent parsed info

# OauthIdentity (if oauth enabled)
oauth_identity.refresh_access_token! # Refresh OAuth token
oauth_identity.profile_picture      # Avatar URL from provider

# WebauthnCredential (if webauthn enabled)
credential.platform?                # Check if platform authenticator
credential.cross_platform?          # Check if security key

# Team (if teams enabled)
team.add_member(user, role: :member)
team.remove_member(user)
team.transfer_ownership(new_owner)

# TeamMember (if teams enabled)
team_member.owner?
team_member.admin?
team_member.can_manage_members?

# Notification (if notifications enabled)
notification.read?                  # Check if notification was read
notification.mark_as_read!          # Mark as read
user.notifications.unread           # Unread notifications
user.notification_preference_for(type) # Get preference for notification type

# WebhookEndpoint (if webhooks enabled)
webhook.active?                     # Check if endpoint is active
webhook.subscribes_to?(event_name)  # Check if subscribed to event
webhook.test_delivery(event)        # Send test webhook

# WebhookDelivery (if webhooks enabled)
delivery.delivered?                 # Check if successfully delivered
delivery.failed?                    # Check if permanently failed
delivery.retry!                     # Manual retry
```

---

## Implementation Roadmap

> **Note on Custom Model Names**: Throughout this roadmap, references to `User`, `Team`, `users` table, `current_user`, etc. are examples using default naming. All implementations must support custom model names configured during installation (e.g., `Admin`, `Organization`). This includes:
> - Generators accepting model name arguments
> - Migrations using configured table names and foreign keys
> - Models using configured class names in associations
> - Helpers and routes using configured naming (e.g., `current_admin` instead of `current_user`)
> - See "Model & Table Name Customization" section for complete specifications

### Phase 1: Core Foundation & Generators (Week 1-2)

**Generators**:

**Core Setup**:
- [ ] `rails g better_auth:install [USER_MODEL] [ORGANIZATION_MODEL]` - Creates initializer + locale files with custom model names
  - Accepts optional arguments for model naming (default: User, Organization)
  - Stores model names in initializer config (read-only after generation)
  - All subsequent generators read model names from initializer
- [ ] `rails g better_auth:migrations` - Generates base migrations (6 tables) using configured model names
- [ ] `rails g better_auth:uninstall` - Removes all migrations

**Feature Generators** (migration-based):
- [ ] `rails g better_auth:add_password` - Adds password_digest to configured user table (e.g., admins)
- [ ] `rails g better_auth:add_sms` - Adds sms_number to configured user table
- [ ] `rails g better_auth:add_sessions` - Creates sessions table (e.g., admin_sessions) with proper foreign keys
- [ ] `rails g better_auth:add_email_confirmation` - Adds email verification columns to configured user table
- [ ] `rails g better_auth:add_oauth` - Creates oauth_identities table (e.g., admin_oauth_identities)
- [ ] `rails g better_auth:add_webauthn` - Creates webauthn_credentials table (e.g., admin_webauthn_credentials)
- [ ] `rails g better_auth:add_organizations` - Creates organization tables (organizations, organization_members, organization_invitations)
- [ ] `rails g better_auth:add_audit_log` - Creates audit_logs table (e.g., admin_audit_logs)
- [ ] `rails g better_auth:add_webhooks` - Creates webhook tables (e.g., admin_webhook_endpoints)
- [ ] `rails g better_auth:add_notifications` - Creates notification tables (e.g., admin_notifications)

**View & Controller Generators**:
- [ ] `rails g better_auth:views` - Generates all views (login, signup, 2FA, etc.)
- [ ] `rails g better_auth:views:core` - Only core views (login, signup)
- [ ] `rails g better_auth:views:passwords` - Password reset views
- [ ] `rails g better_auth:views:otp` - 2FA setup views
- [ ] `rails g better_auth:views:oauth` - OAuth callback views
- [ ] `rails g better_auth:views:webauthn` - WebAuthn views
- [ ] `rails g better_auth:views:organizations` - Organization management views

**Email & Localization Generators**:
- [ ] `rails g better_auth:mailers` - Generates all 5 mailers + templates
- [ ] `rails g better_auth:mailer_previews` - ActionMailer previews for development
- [ ] `rails g better_auth:locales` - English locale file (base template)

**Initializer**:
- [ ] Configuration DSL with all options
- [ ] Model name configuration (user_class_name, organization_class_name, and all 15 derived models)
  - Read from generator arguments during installation (defaults: User, Organization)
  - Read-only after generation (require uninstall + reinstall to change)
  - Used by all subsequent generators and runtime code
- [ ] Feature toggles (password_enabled, sms_passwordless, otp_enabled, audit_log_enabled)
- [ ] Password policy configuration (min_length, complexity, breach_detection)
- [ ] Default values
- [ ] Validation of config values

**Base Migrations** (6 tables):
- [ ] `users` (or configured name, e.g., `admins`) - email only, no password_digest or sms_number
- [ ] `passwordless_challenges` (or `admin_passwordless_challenges`) - with `user_id` (or `admin_id`) foreign key
- [ ] `otp_settings` (or `admin_otp_settings`) - with dynamic foreign key
- [ ] `otp_recovery_codes` (or `admin_otp_recovery_codes`) - with dynamic foreign key
- [ ] `device_fingerprints` (or `admin_device_fingerprints`) - with dynamic foreign key
- [ ] `rate_limit_logs` (or `admin_rate_limit_logs`) - no foreign key, uses identifier string

**Models**:
- [ ] Base models with associations using configured class names
  - Example: `Admin` has_many `admin_passwordless_challenges`, class_name: 'AdminPasswordlessChallenge'
- [ ] ActiveRecord validations
- [ ] Scopes (e.g., `admin_passwordless_challenges.active`)
- [ ] Authenticatable model with `has_secure_password` (when password_digest present)
- [ ] Dynamic association generation based on configured model names

---

### Phase 2: Passwordless Authentication - Email Only (Week 3-4)

**Core Service**:
- [ ] `BetterAuth::PasswordlessService`
  - [ ] `request_challenge(email:, delivery_method:, request:)`
  - [ ] `verify_challenge(token:, request:)`
  - [ ] Token generation (UUID v4)
  - [ ] Token hashing (SHA-256)
  - [ ] Expiration handling

**Email Delivery**:
- [ ] ActionMailer integration
- [ ] Magic link email template
- [ ] Configurable TTL (default: 15 minutes)
- [ ] Email delivery queue (ActiveJob)

**Controller Concern**:
- [ ] `BetterAuth::Authenticatable` module
- [ ] Helper methods dynamically named based on configured model:
  - `current_user` (or `current_admin` for Admin model)
  - `authenticated?` (or `admin_signed_in?` for Admin model)
  - `require_authentication` (or `authenticate_admin!` for Admin model)
  - `sign_in(user)` and `sign_out` methods (model-agnostic)

**Session Management**:
- [ ] Session creation/destruction
- [ ] **CRITICAL**: Session ID regeneration after login (prevents session fixation)
- [ ] Cookie handling (HttpOnly, Secure, SameSite)
- [ ] CSRF protection integration

**Session Fixation Prevention**:
```ruby
# CRITICAL: Always regenerate session ID after authentication
def sign_in(user)
  reset_session  # Regenerate session ID to prevent fixation attack
  session[:user_id] = user.id
  session[:authenticated_at] = Time.current
end

def sign_out
  reset_session  # Clear all session data
end
```

---

### Phase 3: Password Authentication (Optional, Week 5)

**Generator**:
- [ ] `rails g better_auth:add_password` creates migration
- [ ] Migration adds `password_digest` column to users
- [ ] Rollback support

**Password Service**:
- [ ] `BetterAuth::PasswordService`
  - [ ] `authenticate(email:, password:, request:)` - Login with password
  - [ ] `reset_password_request(email:)` - Send reset email
  - [ ] `reset_password(token:, new_password:)` - Complete reset
  - [ ] `change_password(user:, old_password:, new_password:)` - User change

**Password Features**:
- [ ] Integration with `has_secure_password` (bcrypt)
- [ ] Password validation (min_length, complexity)
- [ ] Password reset flow (magic link based)
- [ ] Breach detection (HaveIBeenPwned API integration)
- [ ] Rate limiting for password attempts

**Configuration**:
- [ ] `config.password_enabled = true/false`
- [ ] `config.password_min_length` (default: 8)
- [ ] `config.password_complexity` (:low, :medium, :high)
- [ ] `config.password_breach_detection` (default: false)
- [ ] `config.bcrypt_cost` (default: 12)

**UI Helpers**:
- [ ] Hybrid login form (passwordless OR password)
- [ ] Password reset form
- [ ] Password change form
- [ ] "Forgot password?" flow

---

### Phase 4: SMS Passwordless (Optional, Week 6)

**Generator**:
- [ ] `rails g better_auth:add_sms` creates migration
- [ ] Migration adds `sms_number` column to users
- [ ] Rollback support

**SMS Service**:
- [ ] Lambda/adapter pattern for SMS delivery
- [ ] 6-digit OTP generation
- [ ] Shorter TTL (default: 5 minutes)
- [ ] Context object passed to lambda (user, request, challenge)

**Configuration**:
- [ ] `config.sms_passwordless = true/false`
- [ ] `config.sms_delivery = ->(phone_number:, code:, context:) { ... }`
- [ ] No gem dependencies for SMS (user brings their own)

**Adapter Examples** (documentation):
- [ ] Twilio example implementation
- [ ] AWS SNS example implementation
- [ ] Vonage example implementation
- [ ] Custom API example implementation

---

### Phase 5: OTP Support (Week 7-8)

**OTP Service**:
- [ ] `BetterAuth::OtpService`
  - [ ] `setup(user:)` - Generate secret, QR code
  - [ ] `verify(user:, code:)` - Validate TOTP/HOTP
  - [ ] `generate_recovery_codes(user:)` - Create 9 backup codes

**TOTP/HOTP**:
- [ ] Integration with `rotp` gem
- [ ] Secret generation and encryption
- [ ] QR code generation (`rqrcode` gem)
- [ ] Time window configuration (default: 30 seconds)

**Recovery Codes**:
- [ ] Generate 9 codes per user
- [ ] bcrypt hashing
- [ ] Single-use validation
- [ ] Regeneration logic

**UI Helpers**:
- [ ] Setup wizard flow
- [ ] QR code display helper
- [ ] Recovery code display (one-time)

---

### Phase 6: Device Recognition & Remember Me (Week 9-10)

**Device Service**:
- [ ] `BetterAuth::DeviceService`
  - [ ] `fingerprint(request)` - Multi-layer hash generation
  - [ ] `recognize(user:, fingerprint:)` - Check if device known
  - [ ] `remember(user:, fingerprint:, duration:)` - Create remember_token

**Fingerprinting**:
- [ ] Base layer: User-Agent + IP
- [ ] Enhanced layer: Accept-Language, Accept-Encoding, Timezone
- [ ] Modern layer: Sec-CH-UA client hints
- [ ] Configurable components via `config.fingerprint_components`

**Remember Me**:
- [ ] Token generation (UUID v4, encrypted)
- [ ] Cookie management (long-lived)
- [ ] Token rotation logic (configurable interval)
- [ ] Auto-login flow

**Device Management**:
- [ ] User dashboard helpers
- [ ] Device revocation
- [ ] Stale device cleanup (background job)

---

### Phase 7: Security Features (Week 11-12)

**Rate Limiting**:
- [ ] `BetterAuth::RateLimiter`
  - [ ] `check!(identifier:, action:)` - Enforce limits
  - [ ] `reset(identifier:, action:)` - Clear counter
- [ ] Granular limits per action
- [ ] Configurable thresholds
- [ ] Automatic cleanup of expired logs

**Encryption**:
- [ ] `otp_settings.secret` encryption (Rails 7+ `encrypts` API)
- [ ] `device_fingerprints.remember_token` encryption
- [ ] Key management via credentials

**Token Security**:
- [ ] SHA-256 hashing for passwordless tokens
- [ ] bcrypt for recovery codes
- [ ] Timing-safe comparisons

**Audit Logging** (optional):
- [ ] Generator: `rails g better_auth:add_audit_log`
- [ ] Event tracking (login, otp_enabled, device_added, etc.)
- [ ] Async logging via ActiveJob
- [ ] Retention policy (configurable)
- [ ] Query interface

---

### Phase 8: Developer Experience (Week 13-14)

**Testing Support**:
- [ ] RSpec helpers (`sign_in_as(user)`)
- [ ] Factory examples
- [ ] Test mode (skip rate limiting, etc.)

**Documentation**:
- [ ] README with quick start
- [ ] Configuration guide
- [ ] Migration guide (upgrade scenarios)
- [ ] API reference
- [ ] Security best practices

**Example App**:
- [ ] Demo Rails app with all features
- [ ] UI examples (login, OTP setup, device management)
- [ ] Deployment guide

---

### Phase 9: Polish & Release (Week 15)

**Performance**:
- [ ] Database query optimization
- [ ] Caching strategy (fingerprint lookup, etc.)
- [ ] Background job optimization

**Security Audit**:
- [ ] Third-party security review
- [ ] Penetration testing
- [ ] Dependency audit (`bundle audit`)

**Testing**:
- [ ] 100% test coverage
- [ ] Edge cases (concurrent access, token race conditions)
- [ ] Load testing

**Release**:
- [ ] Semantic versioning (start at 0.1.0)
- [ ] CHANGELOG.md
- [ ] RubyGems release
- [ ] GitHub releases with notes

---

### Phase 10: Session Management (Week 16)

**Generator**:
- [ ] `rails g better_auth:add_sessions` creates migration
- [ ] Migration creates `sessions` table
- [ ] Rollback support

**Session Service**:
- [ ] `BetterAuth::SessionService`
  - [ ] `create(user:, request:)` - Create new session
  - [ ] `find_by_token(token:)` - Lookup session
  - [ ] `revoke(session:)` - Logout specific session
  - [ ] `revoke_all(user:, except:)` - Logout everywhere

**Features**:
- [ ] Multi-device session tracking
- [ ] Session token encryption
- [ ] Link to device_fingerprint (optional)
- [ ] Automatic expiry cleanup
- [ ] Activity tracking (last_used_at)

**UI Helpers**:
- [ ] Active sessions list view
- [ ] Session details (IP, device, location)
- [ ] Revoke button per session
- [ ] "Logout everywhere" button

**Configuration**:
- [ ] `config.sessions_management = true/false`
- [ ] `config.session_ttl = 2.weeks`
- [ ] `config.session_absolute_timeout = 30.days`

---

### Phase 11: Email Confirmation (Week 17)

**Generator**:
- [ ] `rails g better_auth:add_email_confirmation` creates migration
- [ ] Migration adds columns to users table
- [ ] Rollback support

**Email Confirmation Service**:
- [ ] `BetterAuth::EmailConfirmationService`
  - [ ] `send_confirmation(user:)` - Send confirmation email
  - [ ] `confirm(token:)` - Verify email
  - [ ] `request_email_change(user:, new_email:)` - Change email flow

**Features**:
- [ ] Confirmation token generation (hashed)
- [ ] Email templates (confirmation, email change)
- [ ] Token expiration (configurable)
- [ ] Grace period for unconfirmed users
- [ ] Resend confirmation email
- [ ] Admin manual confirmation

**Configuration**:
- [ ] `config.email_confirmation_required = true/false`
- [ ] `config.email_confirmation_token_ttl = 24.hours`
- [ ] `config.email_confirmation_grace_period = 3.days`

---

### Phase 12: Security Alerts (Week 18)

**Security Alerts System**:
- [ ] `BetterAuth::SecurityAlerts`
  - [ ] `detect_anomaly(user:, request:)` - Anomaly detection
  - [ ] `notify(user:, event:, channels:)` - Send notifications

**Detection Logic**:
- [ ] New device login detection
- [ ] Impossible travel detection (geolocation)
- [ ] Unusual time/location analysis
- [ ] Failed login attempt tracking

**Notification Channels**:
- [ ] Email notifications (ActionMailer)
- [ ] SMS notifications (if sms enabled)
- [ ] In-app notifications (optional)

**Email Templates**:
- [ ] New device login alert
- [ ] Password changed notification
- [ ] 2FA enabled/disabled alert
- [ ] Suspicious activity warning

**Configuration**:
- [ ] `config.security_alerts = true/false`
- [ ] `config.security_alerts_channels = { new_device: [:email], ... }`
- [ ] `config.security_alerts_throttle = 1.hour`
- [ ] `config.geolocation_enabled = true/false`

---

### Phase 13: OAuth/Social Login (Week 19-20)

**Generator**:
- [ ] `rails g better_auth:add_oauth` creates migration
- [ ] Migration creates `oauth_identities` table
- [ ] Rollback support

**OAuth Service**:
- [ ] `BetterAuth::OauthService`
  - [ ] `authenticate(provider:, code:, request:)` - OAuth callback
  - [ ] `link_provider(user:, provider:, oauth_data:)` - Link account
  - [ ] `unlink_provider(user:, provider:)` - Remove link
  - [ ] `refresh_token(oauth_identity:)` - Token refresh

**Providers** (adapters):
- [ ] Google OAuth 2.0
- [ ] GitHub OAuth 2.0
- [ ] Apple Sign In
- [ ] Microsoft Azure AD

**Features**:
- [ ] Account linking by email
- [ ] Auto-create user on first OAuth login
- [ ] Profile sync (avatar, name)
- [ ] Token encryption (access_token, refresh_token)
- [ ] Multiple providers per user

**Configuration**:
- [ ] `config.oauth_enabled = true/false`
- [ ] `config.oauth_providers = [:google, :github, ...]`
- [ ] Provider credentials (client_id, client_secret)

---

### Phase 14: WebAuthn/Passkeys (Week 21-22)

**Generator**:
- [ ] `rails g better_auth:add_webauthn` creates migration
- [ ] Migration creates `webauthn_credentials` table
- [ ] Rollback support

**WebAuthn Service**:
- [ ] `BetterAuth::WebauthnService`
  - [ ] `registration_options(user:)` - Generate challenge
  - [ ] `register_credential(user:, credential:, name:)` - Store credential
  - [ ] `authentication_options(user:)` - Auth challenge
  - [ ] `verify_authentication(user:, credential:)` - Verify signature

**Features**:
- [ ] Platform authenticators (Face ID, Touch ID, Windows Hello)
- [ ] Cross-platform authenticators (YubiKey, security keys)
- [ ] Multiple credentials per user
- [ ] Credential naming/management
- [ ] Sign count tracking (replay protection)

**Integration**:
- [ ] `webauthn` gem dependency
- [ ] JavaScript helpers for browser API
- [ ] Fallback to email if no credential

**Configuration**:
- [ ] `config.webauthn_enabled = true/false`
- [ ] `config.webauthn_origin = "https://myapp.com"`
- [ ] `config.webauthn_rp_name = "MyApp"`

---

### Phase 15: Teams/Organizations (Week 23-24)

**Generator**:
- [ ] `rails g better_auth:add_teams` creates migrations
- [ ] Migrations create 3 tables (teams, team_members, team_invitations)
- [ ] Rollback support

**Team Service**:
- [ ] `BetterAuth::TeamService`
  - [ ] `create_team(owner:, name:, slug:)` - Create team
  - [ ] `invite_member(team:, email:, role:, invited_by:)` - Send invitation
  - [ ] `accept_invitation(token:, user:)` - Accept invite
  - [ ] `remove_member(team:, user:)` - Remove member

**Features**:
- [ ] Role-based access (owner, admin, member)
- [ ] Team invitations via email
- [ ] Personal workspaces (auto-created)
- [ ] Team switching UI helper
- [ ] Member management

**Models**:
- [ ] Team model with validations
- [ ] TeamMember model with role enum
- [ ] TeamInvitation model with token

**Configuration**:
- [ ] `config.teams_enabled = true/false`
- [ ] `config.teams_personal_workspace = true/false`
- [ ] `config.teams_max_members = 50`

---

### Phase 16: Admin Dashboard (Week 25)

**Admin Engine**:
- [ ] Mountable Rails engine (`BetterAuth::Admin::Engine`)
- [ ] No migration required (uses existing tables)

**Dashboard Features**:
- [ ] User management (list, search, view, suspend)
- [ ] Session overview (all active sessions)
- [ ] Security metrics (failed logins, rate limits)
- [ ] Audit log viewer (filter, search, export)
- [ ] Device management (revoke suspicious)
- [ ] Team management (if teams enabled)

**UI Components**:
- [ ] Responsive design (mobile-friendly)
- [ ] Dark mode support
- [ ] ViewComponent architecture
- [ ] Hotwire/Turbo for reactivity

**Authorization Integration**:
- [ ] Authenticate block (custom logic)
- [ ] Pundit integration
- [ ] CanCanCan integration

**Configuration**:
- [ ] `config.admin_enabled = true/false`
- [ ] `config.admin_path = "/admin/auth"`
- [ ] `config.admin_authenticate_with = -> { ... }`

---

### Phase 17: Polish & Release (Week 26)

**Performance**:
- [ ] Database query optimization
- [ ] Caching strategy (fingerprint lookup, etc.)
- [ ] Background job optimization
- [ ] Memory profiling

**Security Audit**:
- [ ] Third-party security review
- [ ] Penetration testing
- [ ] Dependency audit (`bundle audit`)
- [ ] OWASP compliance check

**Testing**:
- [ ] 100% test coverage
- [ ] Edge cases (concurrent access, token race conditions)
- [ ] Load testing (1000+ concurrent users)
- [ ] Cross-browser testing (WebAuthn)

**Documentation**:
- [ ] Complete README
- [ ] API reference docs
- [ ] Migration guides (from Devise, Authlogic)
- [ ] Video tutorials

**Release**:
- [ ] Semantic versioning (start at 1.0.0)
- [ ] CHANGELOG.md
- [ ] RubyGems release
- [ ] GitHub releases with notes
- [ ] Announcement blog post

---

### Phase 18: Email System & Mailers (Week 27)

**Mailer Generators**:
- [ ] `rails g better_auth:mailers` - Creates all 5 mailers + templates
- [ ] `rails g better_auth:mailer_previews` - Development previews
- [ ] `rails g better_auth:locales` - Email translation files

**5 Mailers**:
- [ ] `PasswordlessMailer` (magic_link_email, code_email)
- [ ] `PasswordMailer` (reset_password_email, password_changed_email)
- [ ] `EmailConfirmationMailer` (confirmation_email, email_change_confirmation)
- [ ] `SecurityAlertMailer` (7 alert types)
- [ ] `TeamMailer` (invitation_email, member_added, etc.)

**Templates**:
- [ ] HTML templates with Tailwind CSS inline styles
- [ ] Text templates for plain-text clients
- [ ] Responsive layout (mobile-friendly)
- [ ] I18n integration

**Configuration**:
- [ ] `config.email_sender`, `config.email_reply_to`
- [ ] `config.email_delivery_method` (:sync/:async)
- [ ] `config.email_subject_prefix`
- [ ] ActionMailer integration

---

### Phase 19: Background Jobs & Cleanup (Week 28)

**5 Cleanup Jobs**:
- [ ] `CleanupPasswordlessChallengesJob` - Delete expired tokens
- [ ] `CleanupRateLimitsJob` - Purge old rate limit logs
- [ ] `CleanupExpiredSessionsJob` - Remove stale sessions
- [ ] `CleanupAuditLogsJob` - Archive/delete old audit logs
- [ ] `RefreshOAuthTokensJob` - Auto-refresh expiring OAuth tokens

**Job Scheduling**:
- [ ] Sidekiq-Cron integration example
- [ ] Whenever gem integration example
- [ ] GoodJob integration example

**Configuration**:
- [ ] `config.cleanup_jobs_enabled`
- [ ] `config.rate_limit_retention_days`
- [ ] `config.audit_log_retention_days`
- [ ] `config.audit_log_archival_enabled`
- [ ] `config.audit_log_archival_storage` (lambda for S3/etc.)

**Monitoring**:
- [ ] Job instrumentation for metrics
- [ ] Failure alerts integration
- [ ] Performance optimization (batching)

---

### Phase 20: Webhooks & Events System (Week 29)

**Event Bus**:
- [ ] `BetterAuth::Events` subscriber pattern
- [ ] 29 event types (aligned with audit_logs + teams)
- [ ] In-app event subscribers
- [ ] Event object structure

**HTTP Webhooks**:
- [ ] `rails g better_auth:add_webhooks` - Creates webhook tables
- [ ] `webhook_endpoints` table
- [ ] `webhook_deliveries` table with retry logic
- [ ] HMAC SHA-256 signature verification

**Webhook Service**:
- [ ] `BetterAuth::WebhookDeliveryService`
- [ ] `DeliverWebhookJob` with exponential backoff
- [ ] Retry schedule (5 attempts)
- [ ] Failure notifications

**Configuration**:
- [ ] `config.webhooks_enabled`
- [ ] `config.webhook_endpoints` (array of hashes)
- [ ] `config.webhook_max_attempts`
- [ ] `config.webhook_retry_schedule`
- [ ] `config.webhook_delivery_retention_days`

**Admin UI**:
- [ ] Webhook management dashboard
- [ ] Delivery history viewer
- [ ] Manual retry interface
- [ ] Test webhook feature

---

### Phase 21: IP Geolocation Service (Week 30)

**Geolocation Integration**:
- [ ] Lambda/adapter pattern for geolocation providers
- [ ] 4 provider examples in documentation:
  - [ ] MaxMind GeoLite2 (free, local DB)
  - [ ] IPStack (API-based, paid)
  - [ ] IPInfo (API-based, freemium)
  - [ ] IP2Location (local DB + API)

**Caching**:
- [ ] Redis cache integration
- [ ] In-memory cache for development
- [ ] Configurable TTL

**Configuration**:
- [ ] `config.geolocation_enabled`
- [ ] `config.geolocation_service` (lambda)
- [ ] `config.geolocation_cache_enabled`
- [ ] `config.geolocation_cache_ttl`
- [ ] `config.geolocation_anonymize_ip` (GDPR)
- [ ] `config.geolocation_precision` (:country/:region/:city)

**Integration**:
- [ ] Automatic usage in SecurityAlertMailer
- [ ] Automatic usage in AuditLog (if enabled)
- [ ] Anomaly detection (impossible travel)
- [ ] Manual API: `BetterAuth.geolocate(ip)`

**Privacy & Compliance**:
- [ ] IP anonymization option
- [ ] Country-only fallback
- [ ] Graceful degradation if service unavailable

---

### Phase 22: In-App Notifications (Week 31)

**Notifications System**:
- [ ] `rails g better_auth:add_notifications` - Creates notification tables
- [ ] `notifications` table
- [ ] `notification_preferences` table
- [ ] 8 notification types (aligned with security alerts)

**Notification Service**:
- [ ] `BetterAuth::NotificationService`
- [ ] Integration with Events system
- [ ] User preference checking
- [ ] Automatic creation for key events

**UI Components**:
- [ ] Notification badge (polling-based)
- [ ] Unread count API endpoint
- [ ] Notifications dropdown/page
- [ ] Mark as read functionality
- [ ] Preferences management UI

**Configuration**:
- [ ] `config.notifications_enabled`
- [ ] `config.notifications_polling_interval`
- [ ] `config.notifications_retention_days`
- [ ] `config.notifications_auto_read_after`

**Cleanup**:
- [ ] `CleanupNotificationsJob` - Delete old read notifications
- [ ] Auto-mark old unread as read

---

### Phase 23: Error Handling & Recovery (Week 32)

**Exception Hierarchy**:
- [ ] `BetterAuth::Error` base class
- [ ] Authentication errors (InvalidCredentials, AccountLocked, etc.)
- [ ] Token errors (TokenExpired, TokenInvalid, etc.)
- [ ] Rate limit errors (RateLimitExceeded)
- [ ] MFA errors (MfaRequired, InvalidOtpCode, etc.)
- [ ] OAuth errors (OAuthProviderError, OAuthTokenExpired)
- [ ] Delivery errors (SmsDeliveryError, EmailDeliveryError)
- [ ] WebAuthn errors (WebAuthnVerificationFailed)
- [ ] Configuration errors (MissingConfiguration)

**Error Tracking Integration**:
- [ ] `config.error_tracking` lambda
- [ ] Sentry integration example
- [ ] Rollbar integration example
- [ ] Automatic error reporting for delivery failures

**Fallback Strategies**:
- [ ] SMS → Email fallback
- [ ] OAuth token refresh retry with exponential backoff
- [ ] Geolocation fallback (country-only)
- [ ] Rate limiting graceful degradation

**Configuration**:
- [ ] `config.error_tracking_enabled`
- [ ] `config.sms_fallback_to_email`
- [ ] `config.geolocation_fallback`
- [ ] `config.rate_limiting_degradation` (:warn/:disable/:error)
- [ ] Retry configuration (attempts, timeouts)

**User-Friendly Errors**:
- [ ] Controller rescue_from helpers
- [ ] I18n error messages
- [ ] Proper HTTP status codes

---

### Post-Release Roadmap

**Future Features** (based on community feedback):
- [ ] GraphQL API integration
- [ ] Mobile SDK (iOS, Android)
- [ ] SSO (SAML, LDAP)
- [ ] Advanced bot detection
- [ ] Behavioral biometrics

---

## Dependencies

**Required**:
- Ruby >= 3.0
- Rails >= 7.0
- ActiveRecord
- ActiveJob (for async tasks)

**Optional** (for core features):
- `rqrcode` - QR code generation (TOTP setup)
- `rotp` - TOTP/HOTP implementation
- `bcrypt` - Recovery code hashing (already included in Rails)
- `webauthn` - WebAuthn/Passkeys support (if using webauthn)
- `omniauth-*` - OAuth providers (e.g., `omniauth-google-oauth2`, `omniauth-github`)

**User-Provided** (for SMS, if enabled):
- Any SMS provider gem (Twilio, AWS SNS, Vonage, etc.)
- User implements SMS delivery via `config.sms_delivery` lambda
- No required gem dependency - bring your own provider

---

## License

MIT License - see LICENSE.txt

---

## Contributing

See CODE_OF_CONDUCT.md for community guidelines.

**Key Areas for Contribution**:
- Additional SMS providers (AWS SNS, Vonage, etc.)
- WebAuthn/Passkey support
- Admin dashboard
- Internationalization (I18n)
- Performance optimizations
