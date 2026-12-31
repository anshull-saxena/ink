# hinglish-tiny-tdt · Coming soon

English and Hindi often share a sentence. We want the recognizer to follow changes in either direction without deciding which language the entire utterance belongs to first. Romanized Hindi keeps both languages in one script, including when the sentence contains names or technical terms.

## What we're building

- A streaming Zipformer2-TDT recognizer designed for 24–26 million parameters, trained from random initialization. The proposed 1,000-hour pilot is 35% English with an emphasis on Indian accents, 35% Hindi, and 30% naturally mixed speech.
- A shared 2,048-token vocabulary, with punctuation, capitalization and paragraph breaks predicted from speech and context. A pause after a complete sentence can add a paragraph when the model misses one.
- INT4 CPU inference. The **15 MiB** limit covers the encoder, decoder, joiner, speech detector, tokenizer and configuration together. It is not an installer or RAM figure.

## What teams should be able to verify

We plan to measure the exported model, not just the training checkpoint. The targets are **p95 below 300 ms** from chunk arrival to partial text, **under 250 MB peak RSS** over ten minutes, and **RTF below 0.08** on one M5 Pro CPU thread over at least 30 minutes of held-out audio. The stretch goal is below 0.05. We'll compare one and four threads and report cold starts separately.

Accuracy reporting will separate Indian English, Romanized Hindi, conversational Hinglish and long-form speech. We'll measure errors within two words of each language switch, punctuation F1, and exact and near-miss paragraph boundaries with and without the pause rule. The INT4 target is less than one percentage point of additional word error in every bucket versus FP16.

These are plans, not verified results or deployment guarantees. There is no bilingual pack in Ink today. No training audio is collected from Ink users.
