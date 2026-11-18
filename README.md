# foo_out_wasapi_advanced

Enjoy audio!

<img width="740" height="546" alt="Screenshot 2026-11-11 025641" src="https://github.com/user-attachments/assets/155e3301-8d08-4c31-928b-dcdde3053d2e" />

## features

- multiplatform (x86, x64 & ARM)
- offers both Shared and Exclusive modes
- configurable bit depth in `Devices` pane
  - dithering optional for 16-bit output
- capable of auto-detecting and matching your audio device's configured sample rate
  - uses the foobar2000 built-in resampler when enabled
- helpful tooltips to explain every feature
  - hover over any option for a more detailed explanation
- full range of WASAPI features exposed to the user
  -  tweak everything to your heart's content

## push vs event

This driver operates in Event mode only.<details>
When doing research to make this component, I checked Microsoft developer documentation as well as user reports of experiences using either mode. The event callback method is not explicitly recommended, but repeatedly encouraged for use throughout to Microsoft developer documentation. The page for IAudioClient::Initialize implies that older software may have not used event mode because Vista only offered that in Shared mode. Separately, Event vs Push mode discussion seems to generally be from the early 2010's, and rarely revisited since then. I did find several instances of people explicitly asking if a particular driver used event rather than push. As far as I can tell, event mode seems to be suggested/preferred in all cases, whereas I couldn't find any definitive examples of push mode working better for somebody, or being desired over event for that matter. For these reasons, I've decided not to add the complexity of more output modes for something that seems generally unwanted and not beneficial for audio quality (if it does indeed increase jitter).
</details>
