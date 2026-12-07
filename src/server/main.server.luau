-- Script do servidor (aparece em ServerScriptService > Server > main)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Hello = require(ReplicatedStorage.Shared.Hello)

print(Hello.mensagem("servidor"))
