module PageTemplates
  class InstantiateService
    NotaNotBlank = Class.new(StandardError)

    class << self
      def call(template:, workspace:, created_by:, title: nil, parent_page_id: nil)
        snapshot = template.snapshot_json
        ActiveRecord::Base.transaction do
          page = Page.create!(
            workspace: workspace,
            created_by: created_by,
            parent_page_id: parent_page_id,
            title: title.to_s.strip.presence || snapshot["page_title"].presence || template.name
          )
          instantiate_blocks!(snapshot: snapshot, page: page, created_by: created_by, workspace: workspace)
          page
        end
      end

      def can_apply_to_nota?(page:, blocks:)
        return false unless page.page_kind == "nota" && !page.archived? && !page.locked? && !page.remove_blocks?
        return true if blocks.empty?
        return false unless blocks.one?

        block = blocks.first
        block.parent_block_id.nil? && block.block_type == "paragraph" && block.content_json == Block::DEFAULT_CONTENT &&
          block.embed_url.blank? && !block.asset.attached?
      end

      def apply_to_blank_nota!(template:, page:, created_by:)
        snapshot = template.snapshot_json
        page.with_lock do
          blocks = page.blocks.active.limit(2).lock.to_a
          unless can_apply_to_nota?(page: page, blocks: blocks)
            raise NotaNotBlank, "Open a blank nota to use this template."
          end

          instantiate_blocks!(snapshot: snapshot, page: page, created_by: created_by, workspace: page.workspace, starter: blocks.first)
          if page.title == "Untitled"
            page.update!(title: snapshot.fetch("page_title"))
          else
            page.touch
          end
        end
      end

      private

      def instantiate_blocks!(snapshot:, page:, created_by:, workspace:, starter: nil)
        block_mapping = {}
        Array(snapshot["blocks"]).each do |snapshot_block|
          parent_key = snapshot_block["parent_key"].to_s
          parent_id = parent_key.present? ? block_mapping[parent_key] : nil

          if starter && parent_id
            # Keep the editor's block ID so an in-flight save can still reach the first notes panel.
            block = starter
            starter = nil
            block.update!(parent_block_id: parent_id)
          else
            block = page.blocks.create!(
              workspace: workspace,
              created_by: created_by,
              parent_block_id: parent_id,
              block_type: snapshot_block["block_type"].presence || "paragraph",
              content_json: snapshot_block["content_json"].presence || Block::DEFAULT_CONTENT.deep_dup,
              **snapshot_block.slice("position").symbolize_keys,
              embed_url: snapshot_block["embed_url"]
            )
          end

          blob_id = snapshot_block["attachment_blob_id"]
          if blob_id.present?
            blob = ActiveStorage::Blob.find_by(id: blob_id)
            block.asset.attach(blob) if blob.present?
          end

          block_mapping[snapshot_block["key"].to_s] = block.id
        end
      end
    end
  end
end
