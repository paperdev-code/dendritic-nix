(register-openai-compatible-provider
  :name "deepseek"
  :endpoint "https://api.deepseek.com/chat/completions"
  :models-endpoint "https://api.deepseek.com/models"
  :models '((:name "deepseek-flash" :context-window 1000000))
  :api-key-environment-variable "DEEPSEEK_API_KEY"
  :reasoning-parameter "reasoning_effort"
  :stream-usage-p t)

(setf (config :model-provider) "deepseek")
(setf (config :model) "deepseek-flash")
(setf (config :reasoning-effort) "none")
