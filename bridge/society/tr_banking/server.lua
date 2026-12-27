-- tr_banking keeps the job accounts itself on a server without another banking script for them.
local bank = exports.tr_banking
local bridge = {}

function bridge.getMoney(job) return bank:getJobMoney(job) end
function bridge.removeMoney(job, amount, reason) return bank:removeJobMoney(job, amount, reason) end
function bridge.addMoney(job, amount, reason) return bank:addJobMoney(job, amount, reason) end

return bridge
