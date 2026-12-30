# User account configuration
{ username, ... }:
{
  users.users.${username}.home = "/Users/${username}";
}
