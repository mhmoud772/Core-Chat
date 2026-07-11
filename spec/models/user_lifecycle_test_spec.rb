require 'rails_helper'

RSpec.describe 'User Lifecycle Practical Test', type: :model do
  it 'successfully goes through the entire user lifecycle' do
    # 1. Creation / Registration
    user = User.new(
      name: 'Test Lifecycle User', 
      email: "test_lifecycle_#{SecureRandom.hex}@example.com", 
      password: 'Password1!', 
      password_confirmation: 'Password1!'
    )
    expect(user.save).to be true
    expect(user.confirmed?).to be false
    
    # 2. Confirmation
    user.confirm
    expect(user.confirmed?).to be true

    # 3. Association to Account (Role assignment)
    account = create(:account)
    account_user = AccountUser.create(account: account, user: user, role: :administrator)
    expect(user.accounts).to include(account)
    expect(account_user.administrator?).to be true

    # 4. Activity (changing availability)
    account_user.update!(availability: :busy)
    expect(account_user.reload.availability).to eq('busy')

    # 5. Inviting another user
    invited_user = create(:user)
    invited_account_user = AccountUser.create(account: account, user: invited_user, role: :agent, inviter: user)
    expect(invited_account_user.inviter).to eq(user)

    # 6. Removal from account
    account_user.destroy
    expect(user.accounts.reload).not_to include(account)

    # 7. Complete User Deletion
    user_id = user.id
    user.destroy
    expect(User.exists?(user_id)).to be false
  end
end
