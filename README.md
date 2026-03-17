# Nihongo App

A Japanese language learning application with AI-powered features using Gemini API.

## Features

- Word list management
- Flashcards and quizzes
- AI-powered explanations and examples
- Custom AI prompts
- **User API Key Management** - Users can add their own Gemini API keys as backup

## Ruby version

Ruby 3.2+

## System dependencies

- PostgreSQL
- Rails 8.0+

## Configuration

### Environment Variables

The application uses Gemini API for AI features. Configure the following environment variables:

```bash
GEMINI_API_KEY_1=your_primary_key
GEMINI_API_KEY_2=your_secondary_key (optional)
GEMINI_API_KEY_3=your_tertiary_key (optional)
```

### User API Keys

Users can now add their own Gemini API keys through the settings page. When the system keys reach their rate limits, the application will automatically use user-provided keys as fallback.

## Database creation

```bash
rails db:create
```

## Database initialization

```bash
rails db:migrate
```

### Running the migration for User API Keys

The latest migration adds support for user API keys:

```bash
rails db:migrate
```

This will create the `user_api_keys` table with the following schema:
- `user_id` - Foreign key to users table
- `name` - User-friendly name for the API key
- `api_key` - The actual Gemini API key
- `active` - Boolean to enable/disable the key

## How to run the test suite

```bash
rails test
```

## Services

- **Gemini AI Service**: Handles all AI-related API calls with automatic failover between multiple API keys
  - System keys (configured via environment variables)
  - User keys (added through the settings interface)
  - Automatic rotation when keys hit rate limits

## User API Key Management

### For Users

1. Navigate to Settings → API Keys management
2. Click "Quản lý API Keys" (Manage API Keys)
3. Add your Gemini API key with a friendly name
4. The system will automatically use your keys when system keys are exhausted

### Getting a Gemini API Key

1. Visit [Google AI Studio](https://aistudio.google.com/app/apikey)
2. Create a new API key
3. Copy the key and add it to your profile in the app

### Key Features

- **Multiple Keys**: Users can add multiple API keys
- **Named Keys**: Each key has a user-friendly name for easy management
- **Active/Inactive**: Keys can be temporarily disabled without deleting them
- **Automatic Fallback**: System uses user keys when system keys hit rate limits
- **Secure Storage**: API keys are stored securely in the database

## Deployment instructions

TBD

