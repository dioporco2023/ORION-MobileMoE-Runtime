# ORION MobileMoE Runtime V1 — Android ARM64

Kit di compilazione sperimentale, non binario collaudato. Basato sulla documentazione Meta MobileMoE-S-PTE. Non contiene pesi o credenziali.

## Build
Aprire Actions, selezionare ORION MobileMoE ARM64 e Run workflow. Il runner Ubuntu cloud compila il runtime ARM64. Scaricare l'artefatto ORION-MobileMoE-ARM64 se la build riesce. Controllare i log prima di ripetere una build fallita. La build può consumare minuti Actions.

## Test Termux
Estrarre l'artefatto nella home di Termux, verificare `sha256sum -c SHA256SUMS`, eseguire `chmod +x llama_main *.sh` e `LD_LIBRARY_PATH="$PWD" ./llama_main --help`. Accettare la licenza del modello su Hugging Face, poi eseguire `bash download-model.sh s` e `bash run-mobilemoe.sh 'Quanto fa 125 moltiplicato per 37? Rispondi in italiano.'`.

Non inserire token nel repository. La licenza FAIR Noncommercial Research License limita l'uso dei modelli; verificare i termini. Il supporto italiano e l'avvio diretto in Termux non sono ancora collaudati. Nessun supporto GPU, DSpark o GGUF dichiarato.

Fonti: https://huggingface.co/facebook/MobileMoE-S-PTE e https://github.com/pytorch/executorch/tree/v1.6.0
