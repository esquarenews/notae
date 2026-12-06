require "rails_helper"

RSpec.describe "Stripe webhooks", type: :request do
  let(:webhook_secret) { "whsec_spec_only" }

  def signed_headers(payload)
    timestamp = Time.now
    signature = Stripe::Webhook::Signature.compute_signature(timestamp, payload, webhook_secret)
    {
      "CONTENT_TYPE" => "application/json",
      "HTTP_STRIPE_SIGNATURE" => Stripe::Webhook::Signature.generate_header(timestamp, signature)
    }
  end

  it "reconciles signed checkout completion into a trialing workspace subscription" do
    allow(Billing::StripeGateway).to receive(:webhook_secret).and_return(webhook_secret)

    user = User.create!(email: "stripe-owner@example.com", password: "password123")
    workspace = Workspace.create!(name: "Stripe Checkout", slug: "stripe-checkout")
    Membership.create!(workspace: workspace, user: user, role: :owner)
    subscription = workspace.create_workspace_subscription!(
      plan_key: WorkspaceSubscription::PLAN_STARTER,
      status: WorkspaceSubscription::STATUS_INCOMPLETE,
      billing_provider: WorkspaceSubscription::PROVIDER_STRIPE
    )
    trial_end = 7.days.from_now.to_i
    current_period_end = 1.month.from_now.to_i

    allow(Stripe::Subscription).to receive(:retrieve).with("sub_test").and_return(
      {
        id: "sub_test",
        customer: "cus_test",
        status: "trialing",
        trial_end: trial_end,
        current_period_end: current_period_end,
        metadata: { workspace_subscription_id: subscription.id }
      }
    )

    payload = {
      id: "evt_checkout",
      type: "checkout.session.completed",
      data: {
        object: {
          id: "cs_test",
          object: "checkout.session",
          customer: "cus_test",
          subscription: "sub_test",
          metadata: { workspace_subscription_id: subscription.id }
        }
      }
    }.to_json

    expect do
      post stripe_webhook_path, params: payload, headers: signed_headers(payload)
    end.to change(StripeWebhookEvent, :count).by(1)

    expect(response).to have_http_status(:ok)
    subscription.reload
    expect(subscription.status).to eq(WorkspaceSubscription::STATUS_TRIALING)
    expect(subscription.provider_customer_id).to eq("cus_test")
    expect(subscription.provider_subscription_id).to eq("sub_test")
    expect(subscription.trial_ends_at.to_i).to eq(trial_end)
  end

  it "acknowledges signed invoices for unrelated Stripe subscriptions" do
    allow(Billing::StripeGateway).to receive(:webhook_secret).and_return(webhook_secret)
    payload = {
      id: "evt_other_product",
      type: "invoice.paid",
      data: {
        object: {
          id: "in_other_product",
          object: "invoice",
          parent: { subscription_details: { subscription: "sub_other_product" } }
        }
      }
    }.to_json

    expect do
      post stripe_webhook_path, params: payload, headers: signed_headers(payload)
    end.not_to change(WorkspaceSubscription, :count)

    expect(response).to have_http_status(:ok)
    event = StripeWebhookEvent.find_by!(provider_event_id: "evt_other_product")
    expect(event.provider_object_id).to eq("in_other_product")
    expect(event.payload_json.dig("data", "object", "parent", "subscription_details", "subscription")).to eq("sub_other_product")
  end

  it "leaves unlinked workspace subscriptions unchanged for signed one-off invoices" do
    allow(Billing::StripeGateway).to receive(:webhook_secret).and_return(webhook_secret)
    workspace = Workspace.create!(name: "Unlinked Stripe", slug: "unlinked-stripe")
    subscription = workspace.create_workspace_subscription!(
      plan_key: WorkspaceSubscription::PLAN_STARTER,
      status: WorkspaceSubscription::STATUS_INCOMPLETE,
      billing_provider: WorkspaceSubscription::PROVIDER_STRIPE
    )
    payload = {
      id: "evt_one_off_invoice",
      type: "invoice.paid",
      data: { object: { id: "in_one_off", object: "invoice", subscription: nil } }
    }.to_json

    expect do
      post stripe_webhook_path, params: payload, headers: signed_headers(payload)
    end.not_to change { subscription.reload.attributes }

    expect(response).to have_http_status(:ok)
  end

  it "rejects requests without a valid signature when a secret is configured" do
    allow(Billing::StripeGateway).to receive(:webhook_secret).and_return(webhook_secret)

    expect do
      post stripe_webhook_path, params: "{}", headers: { "CONTENT_TYPE" => "application/json" }
    end.not_to change(StripeWebhookEvent, :count)

    expect(response).to have_http_status(:bad_request)
  end

  it "deduplicates Stripe webhook events by provider event id" do
    payload = {
      id: "evt_duplicate",
      type: "customer.subscription.updated",
      data: { object: { id: "sub_missing", object: "subscription", status: "active" } }
    }.to_json

    post stripe_webhook_path, params: payload, headers: { "CONTENT_TYPE" => "application/json" }

    expect do
      post stripe_webhook_path, params: payload, headers: { "CONTENT_TYPE" => "application/json" }
    end.not_to change(StripeWebhookEvent, :count)
  end
end
