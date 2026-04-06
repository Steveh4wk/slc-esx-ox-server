local function stripPrefix(identifier)
    if not identifier then return nil end
    local prefix, id = identifier:match("^(.-):(.+)$")
    if prefix and id then
        return id
    end
    return identifier
end

local query = {
    getAllCharactersQuery = 'SELECT identifier, id, firstname, lastname, dateofbirth, sex, height, accounts, job, job_grade, position, skin FROM users WHERE identifier = ? OR identifier = ? OR identifier = ? OR identifier = ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? ORDER BY id',
    getCharacterCountQuery = 'SELECT COUNT(*) FROM users WHERE identifier = ? OR identifier = ? OR identifier = ? OR identifier = ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ? OR identifier LIKE ?',
    deleteCharacterQuery = 'SELECT identifier FROM users WHERE identifier LIKE ? LIMIT 1',
    tebexSlotsQuery =
    'SELECT COALESCE(SUM(slots_count), 0) FROM ronin_slots WHERE (license = ? OR license = ?) AND claim = 1'
}

return query, stripPrefix
