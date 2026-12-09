module PageTemplates
  class CreateFromPageService
    class << self
      def call(page:, created_by:, name:)
        snapshot_blocks = ordered_blocks(page).map do |block|
          {
            "key" => block.id,
            "parent_key" => block.parent_block_id,
            "block_type" => block.block_type,
            "content_json" => block.content_json,
            "position" => block.position,
            "embed_url" => block.embed_url,
            "attachment_blob_id" => block.asset.attached? ? block.asset.blob_id : nil
          }.compact
        end

        PageTemplate.create!(
          workspace: page.workspace,
          page: page,
          created_by: created_by,
          name: name.to_s.strip.presence || page.title,
          snapshot_json: {
            "page_title" => page.title,
            "blocks" => snapshot_blocks
          }
        )
      end

      private

      def ordered_blocks(page)
        blocks = page.blocks.active.order(:position, :created_at).includes(asset_attachment: :blob).to_a
        blocks_by_id = blocks.index_by(&:id)
        children_by_parent = blocks.group_by(&:parent_block_id)
        ordered = blocks.reject { |block| blocks_by_id.key?(block.parent_block_id) }
        index = 0

        while (block = ordered[index])
          ordered.concat(children_by_parent.fetch(block.id, []))
          index += 1
        end

        ordered | blocks
      end
    end
  end
end
