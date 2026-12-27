local function greet( name,greeting )
return ( greeting or 'Hello' )..', '..name
end

for _,name in ipairs{ 'Ada','Grace','Linus' } do
print( greet( name ) )
end
