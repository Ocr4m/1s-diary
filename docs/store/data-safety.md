# Play Console: Data safety answers

Enter these in Play Console, App content, Data safety. They match the privacy policy in
`docs/privacy/index.html` and the app, which has no `INTERNET` permission.

| Question | Answer |
| --- | --- |
| Does your app collect or share any of the required user data types? | **No** |
| Is all of the user data collected by your app encrypted in transit? | Not asked once you answer "No data collected". The app has no network access at all. |
| Do you provide a way for users to request that their data is deleted? | Not asked once you answer "No data collected". Uninstalling deletes everything the app stored; videos saved to the gallery or shared stay where the user put them. |
| Data types collected | None |
| Data types shared | None |
| Third-party SDKs that collect data | None known. Re-check after adding any plugin. |
| Ads | The app contains no ads (App content, Ads: "No"). |
| Account | The app has no account. |

## Why "no data collected" is right

Play counts data as "collected" when it leaves the device. Photos, videos, children's names and
edits stay in the app's private storage and the app can't send them anywhere. What the user shares
with Share or Save is the user's own action. Play does not count that as collection.

## Check before each release

- `AndroidManifest.xml` still has no `INTERNET` permission (the merged manifest of the release
  build too: look at `build/app/intermediates/merged_manifests/`).
- No new plugin that reads advertising ID, location or other personal data.
- If either changes, update the answers and the privacy policy together.
