# Remove legacy GNOME Keyring PAM hooks. Omasecrets uses its own post-login
# password prompt and does not reuse the login password. The ISO owns
# autologin/session state because it knows whether the target is encrypted.
if [[ -f /etc/pam.d/sddm ]]; then
  sed -i '/-auth.*pam_gnome_keyring\.so/d' /etc/pam.d/sddm
  sed -i '/-password.*pam_gnome_keyring\.so/d' /etc/pam.d/sddm
fi
