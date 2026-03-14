function debugPrint(...)
    if Config and Config.Debug then
        -- Add resource name for better filtering in console
        local args = {...}
        local prefix = "^4[md_realestate]^7"
        print(prefix, table.unpack(args))
    end
end
