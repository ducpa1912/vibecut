# Viết chỉ dẫn giọng đọc trong Voice Room

Chọn **Create → Voiceover → Default expression → Automatic** nếu muốn model tự đọc những đoạn không có chỉ dẫn. Bạn có thể để toàn bộ kịch bản là lời thoại. Khi cần đổi cách đọc, đặt tag ngay trước từ bắt đầu đổi giọng. Mỗi mục trong hàng đợi giữ lựa chọn tại thời điểm thêm. **Continue generation** dùng lại thiết lập của bản đang làm dở.

| Provider trong Voice Room | Automatic gửi gì khi không có tag? | Khi có chỉ dẫn trong lời thoại |
|---|---|---|
| HeyGen Voice Turbo qua OpenRouter | Lời thoại trong trường `input`, không thêm tiền tố cảm xúc | Tag tiếng Anh nằm nguyên tại vị trí bạn viết. |
| MiniMax Speech 2.8 | Văn bản và các thông số giọng, bỏ trường `voice_setting.emotion` | Một bài đọc dùng một yêu cầu và một cảm xúc. Dùng HeyGen nếu cần đổi cảm xúc giữa câu. |
| ElevenLabs Multilingual v2 | Văn bản cùng thông số giọng như stability và similarity | Voice Room lọc chỉ dẫn trong ngoặc vuông trước khi gửi tới model này. |

## HeyGen Voice Turbo

Ví dụ: `Tôi đã kiểm tra rồi. [whispers] Nói nhỏ thôi. [scared] Có ai ngoài cửa. [gasps] Tay nắm vừa xoay.`

- **Cảm xúc và thái độ.** Dùng `[scared]` cho sợ hãi, `[warm]` cho ấm áp, `[suddenly serious]` để chuyển sang nghiêm túc giữa câu. Các tag thuộc nhóm Feelings hoặc Tone nhận mức độ như `[slightly sad]` và `[extremely happy]`.
- **Cách phát âm và vai diễn.** Dùng `[whispers]` cho thì thầm, `[whispering urgently]` cho thì thầm gấp gáp hoặc `[like a news anchor]` cho phong cách đọc bản tin.
- **Âm thanh một lần.** `[gasps]`, `[laughs]`, `[sighs]` thêm một phản ứng tại chỗ. Để diễn hai sắc thái liên tiếp, đặt lời thoại giữa hai tag.
- **Phạm vi.** Viết tag bằng tiếng Anh, chữ thường, kể cả khi đọc tiếng Việt. Tag tác động lên lời phía sau trong cùng đoạn tổng hợp. Khi Voice Room chia kịch bản thành nhiều câu gửi riêng, lặp tag ở đầu câu sau nếu muốn duy trì. HeyGen ước tính khoảng 233 ký tự tiếng Anh cho một đoạn tác động.
- **Loại voice.** HeyGen công bố hỗ trợ tag cho public voice và instant clone; professional voice không diễn các tag này.

[Bảng tag đầy đủ và bản nghe của HeyGen](https://developers.heygen.com/docs/voices/heygen-voice-audio-tags) · [Route OpenRouter của Voice Room](https://openrouter.ai/heygen/heygen-voice-1-turbo:free)

## MiniMax Speech 2.8 Turbo và HD

Ví dụ: `[scared] Tôi vừa kiểm tra rồi. (gasps) Nhưng ai vừa mở cửa?`

Mỗi bài cloud dài tối đa 5.000 ký tự được gửi trong một yêu cầu TTS. MiniMax nhận một cảm xúc cho toàn bài; với Automatic và không có tag cảm xúc, ứng dụng bỏ trường emotion. Khi kịch bản yêu cầu nhiều sắc thái theo từng đoạn, Voice Room báo trước khi gửi. Âm thanh và khoảng nghỉ vẫn đặt được ngay trong câu.

| Nhu cầu | Cú pháp |
|---|---|
| Cảm xúc gốc | `happy`, `sad`, `angry`, `fearful`, `disgusted`, `surprised`, `calm`, `fluent`. Trong Voiceover có thể viết `[fearful]` hoặc `[scared]`. |
| Thì thầm | Model 2.8 không có whisper. Voice Room ánh xạ `[whispers]` sang `calm`; kết quả vẫn có thể là giọng nói bình thường. |
| Cười, âm đệm | `(laughs)`, `(chuckle)`, `(groans)`, `(humming)`, `(emm)` |
| Hơi thở | `(breath)`, `(pant)`, `(inhale)`, `(exhale)`, `(gasps)`, `(sighs)` |
| Mũi, miệng, họng | `(coughs)`, `(clear-throat)`, `(sniffs)`, `(snorts)`, `(burps)`, `(lip-smacking)`, `(hissing)`, `(sneezes)` |
| Khoảng nghỉ | Đặt `<#0.65#>` giữa hai đoạn có lời. API chấp nhận 0,01–99,99 giây và tối đa hai chữ số thập phân. |

[Schema MiniMax T2A, gồm emotion, pause và interjection](https://platform.minimax.io/docs/api-reference/speech-t2a-http.md)

## ElevenLabs

**Trong Voice Room**, adapter hiện dùng Multilingual v2. Với Automatic, hãy viết lời thoại và dấu câu theo nhịp bạn muốn. Các tag như `[whispers]` hay `[scared]` bị loại khi chuẩn bị lời cho model này. Stability và similarity là các thông số giọng riêng. ElevenLabs cũng công bố cú pháp SSML cho khoảng nghỉ trên Multilingual v2, ví dụ `Chờ một chút.<break time="0.8s" /> Tôi nghe thấy rồi.`

**Khi dùng Eleven v3, v4 hoặc v4 Turbo qua client hỗ trợ**, có thể đặt chỉ dẫn âm thanh trực tiếp trong script. Ví dụ: `Tôi nghe rồi. [whispers] Ở yên đây. [sighs] Hóa ra là tiếng gió.` Chọn tag ở đúng điểm đổi cách đọc. Với v3/v4, dùng tag như `[short pause]` hoặc dấu câu để điều khiển nhịp. Sắc thái thực tế phụ thuộc cả giọng đã chọn.

[ElevenLabs Audio Tags](https://elevenlabs.io/docs/help-center/product/core-capabilities/text-to-speech/how-do-audio-tags-work-with-eleven-v3-and-v4) · [Khoảng nghỉ theo từng model](https://elevenlabs.io/docs/help-center/product/core-capabilities/text-to-speech/how-can-i-add-pauses)
