class WorkspaceHomeChannel < ApplicationCable::Channel
  def subscribed
    user = connection.current_user
    workspace = WorkspacePolicy::Scope.new(user, Workspace).resolve.find_by(id: params[:workspace_id])
    return reject unless workspace && WorkspacePolicy.new(user, workspace).show?

    stream_from self.class.stream_name(workspace.id)
  end

  def self.stream_name(workspace_id)
    "workspace:#{workspace_id}:home"
  end

  # Members can have different private calendars and grids. Only signal a change.
  def self.refresh(workspace_id)
    ActionCable.server.broadcast(stream_name(workspace_id), { type: "refresh" })
  rescue StandardError => error
    Rails.error.report(error, handled: true)
  end
end
