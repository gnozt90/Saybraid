# Saybraid

A native Mac app for continuing one conversation across ChatGPT, Gemini, Claude, Meta Muse and Grok Bot. Choose a provider for each turn, search past chats, pin threads and export Markdown.

## Get started

[Download the latest release](https://github.com/gnozt90/Saybraid/releases/latest) for Apple silicon running macOS 14 or later. Unzip Saybraid and move it into Applications. The build is ad hoc signed and has not been notarized by Apple. macOS may block it. You can also build locally from source.

1. Open **Accounts**. Use **Sign in & sync** for ChatGPT, Gemini or Claude. Saybraid looks for enabled model choices in the signed-in web interface. Some providers restrict embedded sign-in.
2. Choose a provider and draft a message. **Share history** includes up to 60,000 characters of recent conversation, including answers from other providers. Turn it off to share only your new question.
3. Review the draft and model in the provider’s interface, then send it there. Use **Get latest reply** or paste the answer, review it and click **Save to thread**.

Muse and Grok Bot use their installed Mac apps. External handoffs copy the prompt to the system clipboard. Grok Bot can prefill short prompts and chooses its own model. Paste the answer back into Saybraid to keep the thread together.

## Privacy and limitations

- Chats and preferences are stored as local, unencrypted JSON in `~/Library/Application Support/Threadline/`. The previous app name and bundle identifier are retained for compatibility.
- Web sessions use macOS WebKit. Browser sign-ins are separate. Your provider’s terms, usage limits and retention policies apply.
- Model discovery and draft insertion depend on the provider’s webpage. Menus can change or omit models. Confirm your selection before sending. Saybraid does not import past conversations from provider accounts.
- Saybraid uses consumer interfaces and requires no API keys. It is independent of the listed providers.

## Build and test

Use an Apple silicon Mac with Xcode or the Swift command-line tools and a macOS SDK. The scripts accept an SDK path via `SDKROOT`.

```sh
git clone https://github.com/gnozt90/Saybraid.git
cd Saybraid
./test.sh
./build.sh
open Saybraid.app
```

The tests use local fixtures and WebKit sample pages. They do not require a provider account. To install in your user Applications folder, run `./install.sh` after building. It quits any running copy and moves the previous Saybraid or Threadline app with the matching identifier to the Trash.
