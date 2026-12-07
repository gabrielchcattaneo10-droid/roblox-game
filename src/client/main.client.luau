-- Script do cliente (aparece em StarterPlayer > StarterPlayerScripts > Client > main)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Hello = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hello"))

print(Hello.mensagem("cliente"))
